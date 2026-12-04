# Laboratorium 8 – Continuous Delivery (CD)

Wdrożysz dwie wersje ProductAPI z Azure Container Registry (ACR) do Azure Container Apps. Sprawdzisz nową rewizję pod jej własnym adresem, a następnie zwiększysz jej udział w ruchu pod wspólnym adresem aplikacji z 20% do 50% i 100%.

```mermaid
flowchart LR
    A[Obraz 2.0 w ACR] --> B[Nowa rewizja]
    B --> C{Czy health zwraca wersję 2.0?}
    C -->|Tak| D[20% ruchu na 2.0]
    D --> E[50% ruchu na 2.0]
    E --> F[100% ruchu na 2.0]
    C -->|Błąd| G[100% ruchu nadal na 1.0]
```

## 1. Otwórz Cloud Shell w trybie PowerShell

W Azure Portal wybierz ikonę `>_` na górnym pasku i ustaw **PowerShell** w Cloud Shell. Azure CLI jest już dostępne i korzysta z Twojego konta z portalu. Wykonuj wszystkie polecenia w jednej sesji Cloud Shell, żeby zachować ustawione zmienne. [Azure Portal](https://portal.azure.com/) ·

Sprawdź, czy aktywna jest subskrypcja, w której masz tworzyć zasoby.

```powershell
az account show --query "{name:name,id:id}" --output table
```

Przed wdrożeniem obowiązkowo zarejestruj dostawcę Azure Container Apps w aktywnej subskrypcji. Poczekaj na zakończenie polecenia.

```powershell
az provider register --namespace Microsoft.App --wait
```

Jeśli w Cloud Shell nie masz jeszcze kopii repozytorium, sklonuj je w katalogu domowym.

```powershell
Set-Location ~
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26s.git
```

Pobierz aktualne materiały i przejdź do katalogu `lab8`.

```powershell
Set-Location ~/wsei-devops-lab-z26s
git pull --ff-only
Set-Location lab8
```

Obrazy `productapi:1.0` i `productapi:2.0` są dostępne do anonimowego pobrania ze wspólnego ACR `wseilab8robcial.azurecr.io`. Skrypt wdrożeniowy ma już wpisany adres rejestru.

## 2. Wdróż i sprawdź wersję 1.0

Ustaw swój identyfikator małymi literami, np. `s123456`. Skrypt infrastruktury aktualizuje rozszerzenie `containerapp` i tworzy środowisko w trybie `ConsumptionOnly`. Jeśli środowisko już istnieje, skrypt sprawdza jego tryb. Do ćwiczenia nadaje się także `WorkloadProfiles`.

```powershell
$student = "s123456"
$resourceGroup = "rg-$student-lab8"
$appName = "productapi-$student"

./deploy-infra.ps1 -StudentName $student
if ($LASTEXITCODE -ne 0) { throw "Przygotowanie infrastruktury nie powiodło się." }

./deploy-app.ps1 -StudentName $student -Version 1
if ($LASTEXITCODE -ne 0) { throw "Wdrożenie 1.0 nie powiodło się." }

$fqdn = az containerapp show --name $appName --resource-group $resourceGroup `
    --query properties.configuration.ingress.fqdn --output tsv
$appUrl = "https://$fqdn"
Invoke-RestMethod "$appUrl/"
Invoke-RestMethod "$appUrl/health"
Invoke-RestMethod "$appUrl/api/products"
```

Przejdź dalej, gdy `/` pokazuje `ProductAPI - Version 1.0 🟢`, `/health` zwraca `status = healthy` i `version = 1.0`, a `/api/products` zwraca listę produktów. Zapisz adres aplikacji i wyniki trzech testów.

**Jeśli masz już środowisko Express lub aplikację utworzoną ręcznie**

- Jeśli skrypt wykryje `Express` albo Azure zwróci `ExpressMultiRevisionModeNotSupported`, ustaw w pierwszej linii bloku swój identyfikator z nowym sufiksem, np. `s123456-cons`, i powtórz **cały krok 2**. W ten sposób nazwy grupy, środowiska i aplikacji będą do siebie pasować. Express pozwala uruchomić wersję 1.0 w trybie `single`, ale do pomiaru 80/20 potrzebujesz dwóch aktywnych rewizji pod tym samym adresem.
- Jeśli limit środowisk w `francecentral` jest wyczerpany, w tym samym bloku dodaj do wywołania `deploy-infra.ps1` parametr `-Location swedencentral` lub wybierz inny region dostępny w Twojej subskrypcji.
- Jeśli aplikacja działa już w trybie `single` w środowisku `ConsumptionOnly` lub `WorkloadProfiles`, zachowaj identyfikator i powtórz krok 2. Skrypt przełączy istniejącą aplikację na `multiple`.
- Jeśli Cloud Shell nadal zgłasza `unrecognized arguments: --environment-mode`, powtórz `git pull --ff-only` z kroku 1. Sprawdź wynik `az extension add --name containerapp --upgrade --allow-preview true` i obecność opcji w `az containerapp env create --help | Select-String -SimpleMatch -Pattern '--environment-mode'` przed ponowieniem kroku 2.

## 3. Sprawdź rewizję 2.0 przed skierowaniem do niej ruchu

`-StageOnly` tworzy nową rewizję bez kierowania do niej ruchu pod wspólnym adresem.

```powershell
./deploy-app.ps1 -StudentName $student -Version 2 -StageOnly
if ($LASTEXITCODE -ne 0) { throw "Wdrożenie 2.0 nie powiodło się." }
```

Pobierz nazwy i adresy aktywnych rewizji. Poniższe polecenia dobiorą rewizje po tagach obrazów. Bezpośredni adres rewizji służy do sprawdzenia `2.0`, a wspólny adres aplikacji do pomiaru podziału ruchu.

```powershell
$candidate = $null
$revisions = az containerapp revision list --name $appName --resource-group $resourceGroup --query "[?properties.active].{revision:name,image:properties.template.containers[0].image,health:properties.healthState,fqdn:properties.fqdn}" --output json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw "Nie udało się odczytać rewizji." }
$revisions | Format-Table revision, image, health

$old = $revisions | Where-Object image -like '*/productapi:1.0' | Select-Object -First 1
$new = $revisions | Where-Object image -like '*/productapi:2.0' | Select-Object -First 1
$oldRevision = $old.revision
$newRevision = $new.revision
$newRevisionFqdn = $new.fqdn
if (-not $oldRevision -or -not $newRevision -or -not $newRevisionFqdn) {
    throw "Poczekaj, aż obie rewizje pojawią się na liście, i powtórz ten blok."
}

Invoke-RestMethod "$appUrl/health" -TimeoutSec 5
$candidate = Invoke-RestMethod "https://$newRevisionFqdn/health" -TimeoutSec 5 -ErrorAction Stop
$candidate
```

Wspólny adres powinien nadal zwracać wersję `1.0`. Zmień wagi dopiero po uzyskaniu `status = healthy` i `version = 2.0` z adresu nowej rewizji. Gdy rewizja jeszcze startuje, poczekaj i powtórz test. Przy utrzymującym się błędzie sprawdź stan rewizji oraz zdarzenia platformy poleceniem `az containerapp logs show --name $appName --resource-group $resourceGroup --type system --tail 20`.

## 4. Zmierz ruch dla 80/20, 50/50 i 0/100

Skieruj 20% ruchu do wersji `2.0`. Po każdej zmianie zapisz skonfigurowane wagi i wyniki 100 żądań do wspólnego adresu. Między żądaniami skrypt czeka 100 ms. Każda kropka oznacza jedną odpowiedź. 🟢 to `1.0`, 🔵 to `2.0`, a `×` oznacza błąd HTTP. W małej próbie proporcje mogą odbiegać od wag. W pomiarach 80/20 i 50/50 powinny pojawić się obie wersje.

```powershell
function Show-AppTraffic {
    az containerapp show --name $appName --resource-group $resourceGroup `
        --query properties.configuration.ingress.traffic --output table
}

function Measure-AppVersion {
    $versions = 1..100 | ForEach-Object {
        if ($_ -gt 1) { Start-Sleep -Milliseconds 100 }

        try {
            $health = Invoke-RestMethod "$appUrl/health" -TimeoutSec 5 -ErrorAction Stop
            Write-Host -NoNewline $health.dot
            $health.version
        } catch {
            Write-Host -NoNewline '×'
            "błąd HTTP"
        }
    }
    Write-Host
    $versions | Group-Object | Select-Object Name, Count
}

if (-not $oldRevision -or -not $newRevision) {
    throw "Najpierw pobierz nazwy obu rewizji w kroku 3."
}
if ($candidate.status -ne 'healthy' -or $candidate.version -ne '2.0') {
    throw "Najpierw potwierdź gotowość rewizji 2.0 w kroku 3."
}
az containerapp ingress traffic set --name $appName --resource-group $resourceGroup --revision-weight "${oldRevision}=80" "${newRevision}=20"
if ($LASTEXITCODE -ne 0) { throw "Zmiana wag nie powiodła się." }
Show-AppTraffic
Measure-AppVersion
```

Jeśli canary działa poprawnie, porównaj pomiar 50/50 z wcześniejszym pomiarem 80/20.

```powershell
az containerapp ingress traffic set --name $appName --resource-group $resourceGroup --revision-weight "${oldRevision}=50" "${newRevision}=50"
if ($LASTEXITCODE -ne 0) { throw "Zmiana wag nie powiodła się." }
Show-AppTraffic
Measure-AppVersion
```

Skieruj cały ruch do wersji 2.0, gdy odpowiedzi z nowej wersji są poprawne. Powtórz pomiar po zastosowaniu zmian.

```powershell
az containerapp ingress traffic set --name $appName --resource-group $resourceGroup --revision-weight "${oldRevision}=0" "${newRevision}=100"
if ($LASTEXITCODE -ne 0) { throw "Zmiana wag nie powiodła się." }
Show-AppTraffic
Measure-AppVersion
```

Jeśli po zmianie wag nowa wersja zwraca błędy, przywróć ruch na działającą wersję `1.0` i potwierdź wynik pod wspólnym adresem. Ten sam krok możesz wykonać jako dodatkowe ćwiczenie po zapisaniu wyniku `0/100`.

```powershell
az containerapp ingress traffic set --name $appName --resource-group $resourceGroup --revision-weight "${oldRevision}=100" "${newRevision}=0"
Invoke-RestMethod "$appUrl/health"
```

## 5. Wyślij wyniki i posprzątaj

Zrób zrzut ekranu z wynikami testów `/`, `/health` i `/api/products` dla `1.0` oraz pomiarami dla podziałów 80/20, 50/50 i 0/100. Jeśli wyniki nie mieszczą się na jednym ekranie, zrób kilka zrzutów. Przy 100% ruchu na `2.0` wszystkie udane odpowiedzi powinny pokazywać `2.0`. Podaj liczbę błędów HTTP, jeśli wystąpiły.

Wyślij zrzuty i adres aplikacji prowadzącemu w Microsoft Teams.

Po wysłaniu wiadomości sprawdź nazwę grupy i usuń własną grupę zasobów utworzoną do Lab 8.

```powershell
az group delete --name $resourceGroup --yes
```

Jeśli podczas ćwiczenia użyto drugiego identyfikatora, sprawdź w portalu również grupę z pierwszej próby. Usuń ją, jeśli zawiera wyłącznie Twoje zasoby z tego laboratorium.

[Dokumentacja podziału ruchu między rewizjami](https://learn.microsoft.com/azure/container-apps/traffic-splitting?pivots=azure-cli)
