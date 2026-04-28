# applyWifi6.ps1
# Aplica configuracion fija para Wi-Fi 6: modo 802.11ax, Dual Band 802.11a/b/g, 6 GHz deshabilitado
# Requiere: PowerShell 5.1+, permisos de administrador

param(
    [string]$AdapterName = "Wi-Fi"
)

$ErrorActionPreference = 'Continue'

function Write-Step { param([string]$M) Write-Host "`n========================================" -ForegroundColor DarkCyan
                                        Write-Host " $M" -ForegroundColor Cyan
                                        Write-Host "========================================" -ForegroundColor DarkCyan }
function Write-OK   { param([string]$M) Write-Host "  [OK]  $M" -ForegroundColor Green }
function Write-Warn { param([string]$M) Write-Host "  [!]   $M" -ForegroundColor Yellow }
function Write-Fail { param([string]$M) Write-Host "  [X]   $M" -ForegroundColor Red }
function Write-Info { param([string]$M) Write-Host "        $M" -ForegroundColor Gray }

function Set-AdapterProp {
    param(
        [string] $Pattern,
        [string] $TargetValue,
        [string] $StepLabel
    )

    Write-Step $StepLabel

    $props = Get-NetAdapterAdvancedProperty -Name $AdapterName -ErrorAction SilentlyContinue |
             Where-Object { $_.DisplayName -match $Pattern }

    if (-not $props) {
        Write-Warn "Propiedad no encontrada en el driver (patron: '$Pattern')."
        Write-Info "El adaptador puede no soportar esta configuracion."
        return
    }

    foreach ($prop in $props) {
        Write-Info "Propiedad    : $($prop.DisplayName)"
        Write-Info "Valor actual : $($prop.DisplayValue)"
        Write-Info "Valor destino: $TargetValue"

        if ($prop.ValidDisplayValues) {
            Write-Info "Valores validos: $($prop.ValidDisplayValues -join ' | ')"
        }

        if ($prop.DisplayValue -eq $TargetValue) {
            Write-OK "Ya tiene el valor correcto. Sin cambios."
            continue
        }

        if ($prop.ValidDisplayValues -and ($TargetValue -notin $prop.ValidDisplayValues)) {
            Write-Warn "El valor '$TargetValue' no esta disponible en este driver."
            Write-Info "Elige uno de los valores validos listados arriba."
            continue
        }

        try {
            Set-NetAdapterAdvancedProperty -Name $AdapterName `
                -RegistryKeyword $prop.RegistryKeyword `
                -DisplayValue    $TargetValue `
                -ErrorAction     Stop
            Write-OK "Cambiado: '$($prop.DisplayValue)' -> '$TargetValue'"
        } catch {
            Write-Fail "Error al aplicar '$TargetValue': $_"
        }
    }
}

# ── Verificar adaptador ──────────────────────────────────────────────────────
Write-Step "Verificando adaptador '$AdapterName'"

$adapter = Get-NetAdapter -Name $AdapterName -ErrorAction SilentlyContinue
if (-not $adapter) {
    Write-Fail "Adaptador '$AdapterName' no encontrado."
    Write-Host "`n  Adaptadores Wi-Fi disponibles:" -ForegroundColor Yellow
    Get-NetAdapter | Where-Object {
        $_.PhysicalMediaType -eq 'Native 802.11' -or
        $_.InterfaceDescription -like '*Wireless*' -or
        $_.InterfaceDescription -like '*Wi-Fi*'
    } | Select-Object Name, Status, InterfaceDescription | Format-Table -AutoSize
    exit 1
}

Write-OK "Adaptador encontrado."
Write-Info "Nombre      : $($adapter.Name)"
Write-Info "Descripcion : $($adapter.InterfaceDescription)"
Write-Info "Estado      : $($adapter.Status)"

# ── Paso 1: Modo 802.11ax ────────────────────────────────────────────────────
Set-AdapterProp `
    -Pattern     'Wireless Mode|802\.11|n/ac/ax|n/a/ac/ax' `
    -TargetValue '802.11ax' `
    -StepLabel   "Paso 1: Forzar modo 802.11ax (Wi-Fi 6)"

# ── Paso 2: Dual Band 802.11a/b/g ───────────────────────────────────────────
Set-AdapterProp `
    -Pattern     'Band|Dual Band|Preferred Band' `
    -TargetValue 'Dual Band 802.11a/b/g' `
    -StepLabel   "Paso 2: Configurar Dual Band 802.11a/b/g"

# ── Paso 3: Deshabilitar 6 GHz ──────────────────────────────────────────────
Set-AdapterProp `
    -Pattern     '6\s*GHz|6GHz' `
    -TargetValue 'Disabled' `
    -StepLabel   "Paso 3: Deshabilitar banda 6 GHz"

# ── Paso 4: Reiniciar adaptador ──────────────────────────────────────────────
Write-Step "Paso 4: Reiniciando adaptador '$AdapterName'"

try {
    Restart-NetAdapter -Name $AdapterName -Confirm:$false -ErrorAction Stop
    Write-OK "Adaptador reiniciado correctamente."
} catch {
    Write-Fail "Error al reiniciar: $_"
}

Write-Host "`n  Configuracion Wi-Fi 6 aplicada.`n" -ForegroundColor Magenta
