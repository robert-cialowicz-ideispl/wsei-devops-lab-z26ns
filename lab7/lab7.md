# Laboratorium 7 — Continuous Delivery w Azure Container Apps

**16 stycznia 2027 · 90 minut**

Wdrożysz dwie wersje ProductAPI z gotowych obrazów w Azure Container Registry. Sprawdzisz nową rewizję pod jej własnym adresem, stopniowo skierujesz do niej ruch i przećwiczysz powrót do poprzedniej wersji.

## 1. Przygotuj środowisko i wdroż wersję 1.0

Pracuj w Azure Cloud Shell w subskrypcji zajęć. Skrypty używają obrazów `productapi:1.0` i `productapi:2.0` ze wspólnego ACR. W pierwszym bloku zmień `s123456` na `s` i swój numer albumu. Jeśli masz już klon, pomiń `git clone` i zapisz zmiany z poprzednich zajęć przed przejściem na `main`. Wybierz jeden terminal i zachowaj sesję do końca ćwiczenia.

Sprawdź, czy `Microsoft.App` ma stan `Registered`. Jeśli brakuje rejestracji, zgłoś to prowadzącemu przed wdrożeniem. Jeżeli domyślny region `francecentral` jest niedostępny, dodaj `-Location` z regionem uzgodnionym na zajęciach do wywołania `deploy-infra.ps1`. Jeśli skrypt wykryje istniejące środowisko Express, użyj nowego identyfikatora, np. `s123456-cons`, w całym bloku.

<details>
<summary>PowerShell w Azure Cloud Shell</summary>

```powershell
Set-Location ~
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26ns.git
Set-Location ~/wsei-devops-lab-z26ns
git switch main
git pull --ff-only
Set-Location lab7
az account show --query '{name:name,id:id}' --output table
az provider show --namespace Microsoft.App --query registrationState --output tsv

$student = 's123456'
$group = "rg-$student-lab7"
$app = "productapi-$student"
./deploy-infra.ps1 -StudentName $student
if ($LASTEXITCODE -ne 0) { throw 'Wdrożenie infrastruktury nie powiodło się.' }
./deploy-app.ps1 -StudentName $student -Version 1
if ($LASTEXITCODE -ne 0) { throw 'Wdrożenie 1.0 nie powiodło się.' }
$fqdn = az containerapp show --name $app --resource-group $group --query properties.configuration.ingress.fqdn --output tsv
$url = "https://$fqdn"
Invoke-RestMethod "$url/"
Invoke-RestMethod "$url/health"
Invoke-RestMethod "$url/api/products"
```

</details>

<details>
<summary>Azure CLI — Linux / macOS</summary>

W Bash w Azure Cloud Shell skrypty wdrożeniowe uruchomisz przez `pwsh`, a pomiary wykonasz przez `curl` i `jq`. Jeśli pracujesz lokalnie, potrzebujesz tych narzędzi, Azure CLI i sesji `az login`.

```bash
cd ~
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26ns.git
cd ~/wsei-devops-lab-z26ns
git switch main
git pull --ff-only
cd lab7
az account show --query '{name:name,id:id}' --output table
az provider show --namespace Microsoft.App --query registrationState --output tsv

student='s123456'
group="rg-$student-lab7"
app="productapi-$student"
deploy_v1() {
  pwsh -NoProfile -File ./deploy-infra.ps1 -StudentName "$student" || return
  pwsh -NoProfile -File ./deploy-app.ps1 -StudentName "$student" -Version 1 || return
  local fqdn
  fqdn=$(az containerapp show --name "$app" --resource-group "$group" --query properties.configuration.ingress.fqdn --output tsv) || return
  url="https://$fqdn"
  curl -fsS "$url/" && printf '\n'
  curl -fsS "$url/health" | jq .
  curl -fsS "$url/api/products" | jq .
}
deploy_v1
```

</details>

Zapisz adres aplikacji i wyniki trzech testów. `/health` ma zwracać `status = healthy` i `version = 1.0`, a `/api/products` listę produktów. Przed przejściem dalej poczekaj na gotowość aplikacji, jeśli jeszcze się uruchamia.

## 2. Przygotuj rewizję 2.0 i sprawdź jej własny adres

`-StageOnly` pozostawia ruch pod wspólnym adresem na poprzedniej rewizji. Odczytaj nazwy i adresy rewizji, a następnie porównaj odpowiedzi `/health` pod dwoma adresami. W razie opóźnienia powtórz odczyt rewizji i testy.

<details>
<summary>PowerShell w Azure Cloud Shell</summary>

```powershell
./deploy-app.ps1 -StudentName $student -Version 2 -StageOnly
if ($LASTEXITCODE -ne 0) { throw 'Wdrożenie 2.0 nie powiodło się.' }

$revisions = az containerapp revision list --name $app --resource-group $group --query "[?properties.active].{name:name,image:properties.template.containers[0].image,fqdn:properties.fqdn}" --output json | ConvertFrom-Json
$revisions | Format-Table
$old = $revisions | Where-Object image -like '*/productapi:1.0' | Select-Object -First 1
$new = $revisions | Where-Object image -like '*/productapi:2.0' | Select-Object -First 1
if (-not $old.name -or -not $new.fqdn) { throw 'Poczekaj na obie rewizje i powtórz odczyt.' }

Invoke-RestMethod "$url/health" -TimeoutSec 5
Invoke-RestMethod "https://$($new.fqdn)/health" -TimeoutSec 5
```

</details>

<details>
<summary>Azure CLI — Linux / macOS</summary>

```bash
pwsh -NoProfile -File ./deploy-app.ps1 -StudentName "$student" -Version 2 -StageOnly
```

Po pomyślnym wdrożeniu odczytaj listę rewizji.

```bash
revisions=$(az containerapp revision list --name "$app" --resource-group "$group" --query '[?properties.active].{name:name,image:properties.template.containers[0].image,fqdn:properties.fqdn}' --output json)
printf '%s\n' "$revisions" | jq .
old=$(printf '%s\n' "$revisions" | jq -r '[.[] | select(.image | endswith("/productapi:1.0"))][0].name // empty')
new=$(printf '%s\n' "$revisions" | jq -r '[.[] | select(.image | endswith("/productapi:2.0"))][0].name // empty')
new_fqdn=$(printf '%s\n' "$revisions" | jq -r '[.[] | select(.image | endswith("/productapi:2.0"))][0].fqdn // empty')
if [ -n "$old" ] && [ -n "$new" ] && [ -n "$new_fqdn" ]; then
  curl -fsS --max-time 5 "$url/health" | jq .
  curl -fsS --max-time 5 "https://$new_fqdn/health" | jq .
else
  printf '%s\n' 'Poczekaj na obie rewizje i powtórz odczyt.'
fi
```

</details>

Wspólny adres ma zwracać `1.0`. Przejdź do zmiany wag po uzyskaniu `status = healthy` i `version = 2.0` z adresu nowej rewizji.

## 3. Zmierz podział ruchu i przećwicz rollback

Ustaw kolejno wagi **80/20**, **50/50** i **0/100** dla `1.0` i `2.0`. Zapisz skonfigurowane wagi oraz liczebność odpowiedzi z każdej wersji. Wynik pomiaru może odbiegać od wag. Przy dwóch dodatnich wagach powinny pojawić się obie wersje. Przy `0/100` udane odpowiedzi powinny pokazywać `2.0`. Jeśli nowa wersja zwraca błędy, wróć od razu do `100/0` i sprawdź `/health`.

<details>
<summary>PowerShell w Azure Cloud Shell</summary>

```powershell
function Measure-Release {
    param([int]$OldWeight, [int]$NewWeight)

    az containerapp ingress traffic set --name $app --resource-group $group --revision-weight "$($old.name)=$OldWeight" "$($new.name)=$NewWeight" --output none
    if ($LASTEXITCODE -ne 0) { throw 'Zmiana wag nie powiodła się.' }
    az containerapp ingress traffic show --name $app --resource-group $group --output table
    $versions = foreach ($request in 1..100) {
        if ($request -gt 1) { Start-Sleep -Milliseconds 100 }
        try { (Invoke-RestMethod "$url/health" -TimeoutSec 5 -ErrorAction Stop).version }
        catch { 'błąd HTTP' }
    }
    $versions | Group-Object | Select-Object Name, Count
}
```

Uruchamiaj po jednym poleceniu, aby sprawdzić wynik przed kolejną zmianą.

```powershell
Measure-Release 80 20
Measure-Release 50 50
Measure-Release 0 100
Measure-Release 100 0
Invoke-RestMethod "$url/health"
```

</details>

<details>
<summary>Azure CLI — Linux / macOS</summary>

```bash
measure_release() {
  az containerapp ingress traffic set --name "$app" --resource-group "$group" --revision-weight "$old=$1" "$new=$2" --output none || return
  az containerapp ingress traffic show --name "$app" --resource-group "$group" --output table || return
  for request in {1..100}; do
    if [ "$request" -gt 1 ]; then sleep 0.1; fi
    if health=$(curl -fsS --max-time 5 "$url/health") && version=$(printf '%s\n' "$health" | jq -er '.version'); then
      printf '%s\n' "$version"
    else
      printf '%s\n' 'błąd HTTP'
    fi
  done | sort | uniq -c
}
```

Uruchamiaj po jednym poleceniu, aby sprawdzić wynik przed kolejną zmianą.

```bash
measure_release 80 20
measure_release 50 50
measure_release 0 100
measure_release 100 0
curl -fsS "$url/health" | jq .
```

</details>

## 4. Oddaj wyniki i posprzątaj

Wyślij w Teams adres aplikacji, wyniki testów `1.0`, odpowiedź z adresu rewizji `2.0`, pomiary dla trzech podziałów ruchu i wynik `/health` po rollbacku. Zaznacz liczbę błędów HTTP, jeśli wystąpiły.

W tej samej sesji wyświetl nazwę grupy przez `echo "$group"`. Po sprawdzeniu, że jest to Twoja grupa `rg-s…-lab7`, uruchom `az group delete --name "$group"` i potwierdź usunięcie. Jeżeli próbowałeś z dodatkowym identyfikatorem, sprawdź w portalu także grupę z pierwszej próby.

[Dokumentacja podziału ruchu między rewizjami](https://learn.microsoft.com/azure/container-apps/traffic-splitting)
