# 13_wifi6_config.ps1
# Fuerza Wi-Fi 6 (802.11ax), desactiva la banda 6 GHz y reinicia el adaptador
# Requiere: PowerShell 5.1+, permisos de administrador

[CmdletBinding()]
param(
    [string]$AdapterName = "Wi-Fi"
)

$ErrorActionPreference = 'Continue'

function Write-Step { param([string]$M) Write-Host "`n>> $M" -ForegroundColor Cyan }
function Write-OK   { param([string]$M) Write-Host "   [OK] $M" -ForegroundColor Green }
function Write-Warn { param([string]$M) Write-Host "   [!]  $M" -ForegroundColor Yellow }
function Write-Fail { param([string]$M) Write-Host "   [X]  $M" -ForegroundColor Red }

# ─── Verificar que el adaptador existe ──────────────────────────────────────
if (-not (Get-NetAdapter -Name $AdapterName -ErrorAction SilentlyContinue)) {
    Write-Fail "Adaptador '$AdapterName' no encontrado."
    Write-Host "`n   Adaptadores Wi-Fi disponibles:" -ForegroundColor Yellow
    Get-NetAdapter | Where-Object { $_.PhysicalMediaType -eq 'Native 802.11' -or $_.InterfaceDescription -like '*Wireless*' -or $_.InterfaceDescription -like '*Wi-Fi*' } |
        Select-Object Name, Status, InterfaceDescription | Format-Table -AutoSize
    exit 1
}

# ─── Paso 1: Forzar Wi-Fi 6 (802.11ax) ─────────────────────────────────────
Write-Step "Paso 1: Forzando Wi-Fi 6 (802.11ax)..."

$modeProps = Get-NetAdapterAdvancedProperty -Name $AdapterName -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -match 'Wireless Mode|802\.11|n/ac/ax|n/a/ac/ax' }

if (-not $modeProps) {
    Write-Warn "Propiedad de modo inalámbrico no encontrada. Propiedades disponibles del adaptador:"
    Get-NetAdapterAdvancedProperty -Name $AdapterName | Select-Object DisplayName, DisplayValue | Format-Table -AutoSize
} else {
    foreach ($prop in $modeProps) {
        # Buscar el valor que contenga "ax" entre los valores válidos del driver
        $axValue = $prop.ValidDisplayValues | Where-Object { $_ -match '\bax\b' } | Select-Object -First 1

        $targetValue = if ($axValue) { $axValue } else { "802.11ax" }

        try {
            Set-NetAdapterAdvancedProperty -Name $AdapterName `
                -RegistryKeyword $prop.RegistryKeyword `
                -DisplayValue $targetValue -ErrorAction Stop
            Write-OK "'$($prop.DisplayName)' → $targetValue"
        } catch {
            Write-Fail "'$($prop.DisplayName)': no se pudo establecer '$targetValue'"
            if ($prop.ValidDisplayValues) {
                Write-Host "      Valores válidos: $($prop.ValidDisplayValues -join ' | ')" -ForegroundColor DarkGray
            }
        }
    }
}

# ─── Paso 2: Desactivar la banda 6 GHz ──────────────────────────────────────
Write-Step "Paso 2: Desactivando la banda 6 GHz..."

$band6Props = Get-NetAdapterAdvancedProperty -Name $AdapterName -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -match '6\s*GHz|6GHz' }

if (-not $band6Props) {
    Write-Warn "Propiedad de banda 6 GHz no encontrada (el adaptador puede no soportarla o ya está desactivada)."
} else {
    foreach ($prop in $band6Props) {
        # Buscar valor "Disabled/Deshabilitado/Desactivado" según el idioma del driver
        $disabledValue = $prop.ValidDisplayValues |
            Where-Object { $_ -match '^Dis|^Des' } |
            Select-Object -First 1

        $targetValue = if ($disabledValue) { $disabledValue } else { "Disabled" }

        try {
            Set-NetAdapterAdvancedProperty -Name $AdapterName `
                -RegistryKeyword $prop.RegistryKeyword `
                -DisplayValue $targetValue -ErrorAction Stop
            Write-OK "'$($prop.DisplayName)' → $targetValue"
        } catch {
            Write-Fail "'$($prop.DisplayName)': no se pudo establecer '$targetValue'"
            if ($prop.ValidDisplayValues) {
                Write-Host "      Valores válidos: $($prop.ValidDisplayValues -join ' | ')" -ForegroundColor DarkGray
            }
        }
    }
}

# ─── Paso 3: Reiniciar el adaptador ─────────────────────────────────────────
Write-Step "Paso 3: Reiniciando el adaptador '$AdapterName'..."

try {
    Restart-NetAdapter -Name $AdapterName -Confirm:$false -ErrorAction Stop
    Write-OK "Adaptador reiniciado correctamente"
} catch {
    Write-Fail "Error al reiniciar el adaptador: $_"
}

Write-Host "`nConfiguracion Wi-Fi 6 completada.`n" -ForegroundColor Magenta
