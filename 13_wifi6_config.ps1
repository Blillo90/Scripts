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

# Muestra un menú numerado y devuelve el valor elegido por el usuario
function Select-FromList {
    param(
        [string]   $Prompt,
        [string[]] $Options,
        [string]   $CurrentValue
    )

    Write-Host "`n   $Prompt" -ForegroundColor Yellow
    for ($i = 0; $i -lt $Options.Count; $i++) {
        $marker = if ($Options[$i] -eq $CurrentValue) { " <-- actual" } else { "" }
        Write-Host ("   [{0}] {1}{2}" -f ($i + 1), $Options[$i], $marker) -ForegroundColor White
    }

    do {
        $raw = Read-Host "   Elige un numero (1-$($Options.Count))"
        $n   = $raw -as [int]
    } while ($n -lt 1 -or $n -gt $Options.Count)

    return $Options[$n - 1]
}

# ─── Verificar que el adaptador existe ──────────────────────────────────────
if (-not (Get-NetAdapter -Name $AdapterName -ErrorAction SilentlyContinue)) {
    Write-Fail "Adaptador '$AdapterName' no encontrado."
    Write-Host "`n   Adaptadores Wi-Fi disponibles:" -ForegroundColor Yellow
    Get-NetAdapter |
        Where-Object { $_.PhysicalMediaType -eq 'Native 802.11' -or
                       $_.InterfaceDescription -like '*Wireless*' -or
                       $_.InterfaceDescription -like '*Wi-Fi*' } |
        Select-Object Name, Status, InterfaceDescription | Format-Table -AutoSize
    exit 1
}

# ─── Paso 1: Forzar Wi-Fi 6 (802.11ax) ─────────────────────────────────────
Write-Step "Paso 1: Modo inalambrico (802.11ax)"

$modeProps = Get-NetAdapterAdvancedProperty -Name $AdapterName -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -match 'Wireless Mode|802\.11|n/ac/ax|n/a/ac/ax' }

if (-not $modeProps) {
    Write-Warn "Propiedad de modo inalambrico no encontrada. Propiedades disponibles del adaptador:"
    Get-NetAdapterAdvancedProperty -Name $AdapterName |
        Select-Object DisplayName, DisplayValue | Format-Table -AutoSize
} else {
    foreach ($prop in $modeProps) {
        if (-not $prop.ValidDisplayValues) {
            Write-Warn "'$($prop.DisplayName)': el driver no expone valores validos. Valor actual: $($prop.DisplayValue)"
            continue
        }

        $chosen = Select-FromList `
            -Prompt  "Propiedad: '$($prop.DisplayName)' — elige el valor a aplicar:" `
            -Options $prop.ValidDisplayValues `
            -CurrentValue $prop.DisplayValue

        try {
            Set-NetAdapterAdvancedProperty -Name $AdapterName `
                -RegistryKeyword $prop.RegistryKeyword `
                -DisplayValue $chosen -ErrorAction Stop
            Write-OK "'$($prop.DisplayName)' → $chosen"
        } catch {
            Write-Fail "'$($prop.DisplayName)': no se pudo establecer '$chosen': $_"
        }
    }
}

# ─── Paso 2: Desactivar la banda 6 GHz ──────────────────────────────────────
Write-Step "Paso 2: Banda 6 GHz"

$band6Props = Get-NetAdapterAdvancedProperty -Name $AdapterName -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -match '6\s*GHz|6GHz' }

if (-not $band6Props) {
    Write-Warn "Propiedad de banda 6 GHz no encontrada (el adaptador puede no soportarla)."
} else {
    foreach ($prop in $band6Props) {
        if (-not $prop.ValidDisplayValues) {
            Write-Warn "'$($prop.DisplayName)': el driver no expone valores validos. Valor actual: $($prop.DisplayValue)"
            continue
        }

        $chosen = Select-FromList `
            -Prompt  "Propiedad: '$($prop.DisplayName)' — elige el valor a aplicar:" `
            -Options $prop.ValidDisplayValues `
            -CurrentValue $prop.DisplayValue

        try {
            Set-NetAdapterAdvancedProperty -Name $AdapterName `
                -RegistryKeyword $prop.RegistryKeyword `
                -DisplayValue $chosen -ErrorAction Stop
            Write-OK "'$($prop.DisplayName)' → $chosen"
        } catch {
            Write-Fail "'$($prop.DisplayName)': no se pudo establecer '$chosen': $_"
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
