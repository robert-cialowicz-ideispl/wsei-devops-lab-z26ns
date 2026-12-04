# Laboratorium 6 — Terraform i infrastruktura jako kod

**19 grudnia 2026 · 90 minut · zdalnie na Teams**

Utworzysz w Azure prywatną VM z siecią i grupą zabezpieczeń (NSG). Dodasz regułę w HCL i zobaczysz, jak `terraform plan` wykrywa zmianę wprowadzoną ręcznie w Azure Portal.

## 1. Przygotuj środowisko i przeczytaj plan

Otwórz Azure Cloud Shell. Użyj subskrypcji, regionu i rozmiaru VM podanych przez prowadzącego. `francecentral` i `Standard_B2ats_v2` w przykładzie zastąp, jeśli ustalono inną parę. Wybierz jeden wariant terminala i zachowaj sesję do zakończenia ćwiczenia. Polecenie `git clone` wykonaj tylko przy pierwszym pobraniu repozytorium. Jeśli masz już klon, zapisz zmiany z poprzednich zajęć przed przejściem na `main`.

<details>
<summary>PowerShell w Azure Cloud Shell</summary>

```powershell
Set-Location ~
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26ns.git
Set-Location ~/wsei-devops-lab-z26ns
git switch main
git pull --ff-only
Set-Location lab6

$env:ARM_SUBSCRIPTION_ID = az account show --query id --output tsv
$env:TF_VAR_resource_group_name = 'rg-lab6-123456-tf'
$env:TF_VAR_location = 'francecentral'
$env:TF_VAR_vm_size = 'Standard_B2ats_v2'
New-Item -ItemType Directory -Force -Path (Join-Path $HOME '.ssh') | Out-Null
$sshKey = Join-Path $HOME '.ssh/lab6_rsa'
if (-not (Test-Path -LiteralPath "$sshKey.pub")) { ssh-keygen -t rsa -b 3072 -f $sshKey }
$env:TF_VAR_ssh_public_key_path = "$sshKey.pub"

az account show --query '{name:name,id:id}' --output table
az group exists --name $env:TF_VAR_resource_group_name
terraform version
```

</details>

<details>
<summary>Azure CLI — Linux / macOS</summary>

Otwórz Bash w Azure Cloud Shell albo użyj lokalnego terminala z Azure CLI i Terraformem. Przy pracy lokalnej zaloguj się wcześniej przez `az login`.

```bash
cd ~
git clone https://github.com/robert-cialowicz-ideispl/wsei-devops-lab-z26ns.git
cd ~/wsei-devops-lab-z26ns
git switch main
git pull --ff-only
cd lab6

export ARM_SUBSCRIPTION_ID="$(az account show --query id --output tsv)"
export TF_VAR_resource_group_name='rg-lab6-123456-tf'
export TF_VAR_location='francecentral'
export TF_VAR_vm_size='Standard_B2ats_v2'
mkdir -p "$HOME/.ssh"
ssh_key="$HOME/.ssh/lab6_rsa"
if [ ! -f "$ssh_key.pub" ]; then ssh-keygen -t rsa -b 3072 -f "$ssh_key"; fi
export TF_VAR_ssh_public_key_path="$ssh_key.pub"

az account show --query '{name:name,id:id}' --output table
az group exists --name "$TF_VAR_resource_group_name"
terraform version
```

</details>

W nazwie grupy zamień `123456` na swój numer albumu. Przy pierwszym podejściu `az group exists` powinno zwrócić `false`. Jeśli pokazuje `true`, sprawdź, czy masz stan Terraform z poprzedniej próby. Przed kolejnym wdrożeniem ustal z prowadzącym, jak wznowić pracę lub posprzątać poprzednie zasoby. Zgłoś też prowadzącemu błąd braku zarejestrowanego `Microsoft.Compute` albo `Microsoft.Network`.

Otwórz [`main.tf`](main.tf). Wskaż, jak odwołania wymuszają utworzenie powiązania podsieci z NSG przed kartą sieciową, a karty sieciowej przed VM. Uruchom polecenia w wybranym terminalu.

```text
terraform init
terraform validate
terraform plan
```

W planie wskaż swoją grupę i sprawdź, jakie zasoby Terraform chce utworzyć.

## 2. Wdróż i zweryfikuj VM

```text
terraform apply
```

Potwierdź przez `yes` po sprawdzeniu planu. W Azure Portal otwórz własną grupę zasobów. Sprawdź, czy `lab6-vm` ma stan wdrożenia `Succeeded` i wyłącznie prywatny adres IP z podsieci `10.60.1.0/24`. Przy błędzie regionu lub limitu VM pokaż prowadzącemu komunikat. Jeśli powstały zasoby, zachowaj stan i posprzątaj je według kroku 4 przed zmianą regionu.

## 3. Dodaj regułę i wykryj rozbieżność

W `main.tf` dodaj własny zasób `azurerm_network_security_rule`. Nazwę grupy zasobów i NSG pobierz przez odwołania do `azurerm_resource_group.lab` i `azurerm_network_security_group.lab`. [Argumenty zasobu w dokumentacji Terraform](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_security_rule)

| Pole | Wartość |
| --- | --- |
| Nazwa w Azure | `deny-vnet-ssh` |
| Priorytet, kierunek, dostęp | `300`, `Inbound`, `Deny` |
| Protokół | `Tcp` |
| Źródło i port źródła | `VirtualNetwork`, `*` |
| Cel i port docelowy | `*`, `22` |

1. Wykonaj `terraform plan`. Po wdrożeniu bazowej konfiguracji plan ma wskazać dodanie jednej reguły. Zastosuj plan poleceniem `terraform apply`.
2. W Azure Portal otwórz `lab6-nsg` → **Inbound security rules** → `deny-vnet-ssh`. Zmień priorytet na `310`. W kodzie zostaw `300`.
3. Zapisz przewidywany wynik i uruchom `terraform plan`. Odszukaj `priority = 310 -> 300`. Ta różnica między konfiguracją Azure a kodem to *drift*.
4. Przywróć `300` przez `terraform apply` albo zachowaj `310`, aktualizując kod. Uzasadnij wybór i uruchom końcowy `terraform plan`, który powinien pokazać zgodność.

## 4. Oddaj pracę i usuń zasoby

Wyślij w Teams fragment planu pokazujący zmianę `310 → 300`, fragment końcowego planu i jednozdaniowe uzasadnienie wybranej wartości.

W tym samym katalogu wykonaj `terraform destroy`. Przed wpisaniem `yes` sprawdź, czy plan usunięcia dotyczy Twojej grupy `rg-lab6-…-tf`. W portalu sprawdź, czy grupa i VM zniknęły. Stan Terraform i klucz SSH przechowuj poza Gitem.
