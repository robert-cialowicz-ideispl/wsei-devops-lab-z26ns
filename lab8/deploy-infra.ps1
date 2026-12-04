# ============================================
# Lab8 - Infrastructure Deployment Script
# ============================================
# Skrypt tworzy grupę zasobów i środowisko Azure Container Apps.
# Użycie: .\deploy-infra.ps1 -StudentName "kowalski"

param(
    [Parameter(Mandatory=$true)]
    [string]$StudentName,
    
    [Parameter(Mandatory=$false)]
    [string]$Location = "francecentral"
)

# Inicjalizacja
$StudentName = $StudentName.ToLower()
$ResourceGroup = "rg-$StudentName-lab8"
$AcaEnv = "aca-env-$StudentName"
$AppName = "productapi-$StudentName"

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "Lab8 - Infrastructure Deployment" -ForegroundColor Cyan
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "Student: $StudentName" -ForegroundColor Yellow
Write-Host "Location: $Location" -ForegroundColor Yellow
Write-Host ""

# Sprawdzenie Azure logowania
Write-Host "[1/3] Sprawdzanie Azure logowania..." -ForegroundColor Yellow
try {
    $account = az account show 2>&1 | ConvertFrom-Json
    Write-Host "[OK] Zalogowany jako: $($account.user.name)" -ForegroundColor Green
} catch {
    Write-Host "[FAILED] Nie jestes zalogowany do Azure. Uruchom: az login" -ForegroundColor Red
    exit 1
}

# Tworzenie Resource Group
Write-Host "`n[2/3] Tworzenie Resource Group: $ResourceGroup..." -ForegroundColor Yellow
$rgExists = az group exists --name $ResourceGroup
if ($rgExists -eq "true") {
    Write-Host "[!] Resource Group juz istnieje" -ForegroundColor DarkYellow
} else {
    az group create --name $ResourceGroup --location $Location --output none
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Host "[OK] Resource Group utworzony" -ForegroundColor Green
}

# Tworzenie Container Apps Environment
Write-Host "`n[3/3] Tworzenie Container Apps Environment: $AcaEnv..." -ForegroundColor Yellow
$environment = az containerapp env show --name $AcaEnv --resource-group $ResourceGroup --output json 2>$null |
    ConvertFrom-Json
$environmentExists = [bool]$environment
if (-not $environmentExists) {
    $createHelp = az containerapp env create --help | Out-String
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    if ($createHelp -match '--environment-mode\b') {
        $modeArgs = @('--environment-mode', 'WorkloadProfiles')
    } elseif ($createHelp -match '--enable-workload-profiles\b') {
        $modeArgs = @('--enable-workload-profiles', 'true')
    } else {
        Write-Error "Zaktualizuj rozszerzenie Container Apps: az extension add --name containerapp --upgrade"
        exit 1
    }

    Write-Host "   (To moze potrwac 2-3 minuty...)" -ForegroundColor Gray
    $environment = az containerapp env create `
        --name $AcaEnv `
        --resource-group $ResourceGroup `
        --location $Location `
        @modeArgs `
        --logs-destination none `
        --output json | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    if (-not $environment) {
        Write-Error "Nie udało się potwierdzić utworzenia środowiska $AcaEnv."
        exit 1
    }
}

if ($environment.properties.environmentMode -eq 'Express') {
    Write-Error "Środowisko $AcaEnv działa w trybie Express. Lab 8 wymaga wielu aktywnych rewizji. Utwórz środowisko Workload Profiles z nowym identyfikatorem, np. $StudentName-wp. Zobacz punkt 2 instrukcji Lab 8."
    exit 1
}

if ($environmentExists) {
    Write-Host "[!] Environment juz istnieje" -ForegroundColor DarkYellow
} else {
    Write-Host "[OK] Environment utworzony" -ForegroundColor Green
}

# Podsumowanie
Write-Host "`n=====================================" -ForegroundColor Cyan
Write-Host "[OK] Infrastruktura gotowa!" -ForegroundColor Green
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "[*] Utworzone zasoby:" -ForegroundColor Yellow
Write-Host "   Resource Group: $ResourceGroup" -ForegroundColor White
Write-Host "   Environment: $AcaEnv" -ForegroundColor White
Write-Host "   App Name: $AppName" -ForegroundColor White
Write-Host ""
Write-Host "[>] Nastepny krok:" -ForegroundColor Cyan
Write-Host "   Uruchom deploy-app.ps1 aby wdrozyc aplikacje" -ForegroundColor Gray
