<#
.SYNOPSIS
  Prueba larga de mkw-recomp en Windows: arranca el juego con un guion de mandos, vigila cada 30 s el log y el
  registro del sistema (nvlddmkm) y para al primer cuelgue. Deja mkw.ini como estaba.

.EXAMPLE
  .\prueba-larga.ps1 -Carpeta 'D:\Juegos\mkw-recomp' -Minutos 30
  .\prueba-larga.ps1 -Carpeta 'D:\Juegos\mkw-recomp' -Minutos 30 -Extra 'audio = none','gpl = 0'

.NOTES
  Hay que lanzarlo desde la sesión de escritorio del usuario (el juego necesita ventana).
  Un "cuelgue" es: el proceso desaparece, el log tiene 'FATAL|device fault|device lost', o Windows registra
  dos eventos de nvlddmkm (Xid 13 / evento 153) desde el inicio de la prueba.
#>
param(
    [Parameter(Mandatory)][string]$Carpeta,          # carpeta con mkw.exe y mkw.ini
    [int]$Minutos = 15,
    [string[]]$Extra = @('audio = none'),            # líneas que se añaden a mkw.ini durante la prueba
    [string]$Guion = (Join-Path $PSScriptRoot 'guion-vuelta-libre.txt'),
    [string]$Salida = (Join-Path $PSScriptRoot ("prueba-larga-{0:yyyyMMdd-HHmm}.txt" -f (Get-Date))),
    [switch]$Seco                                    # solo muestra lo que haría
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $Carpeta 'mkw.exe'
$ini = Join-Path $Carpeta 'mkw.ini'
$log = Join-Path $Carpeta 'logs\mkw.log'
$Guion = (Resolve-Path $Guion).Path

# Claves que la prueba controla: se quitan del ini original y se ponen las de la prueba
$claves = '^\s*(input_script|quick_race|audio|gpu_crumbs_draw|skip_programs|gpl)\s*='
$orig = if (Test-Path $ini) { @(Get-Content $ini) } else { @() }
$nuevo = @("input_script = $Guion") + $Extra + @($orig | Where-Object { $_ -notmatch $claves -and $_ -notmatch '^\[(hacks|diag)\]' })

if ($Seco) {
    "Ejecutable : $exe (existe: $(Test-Path $exe))"
    "Duración   : $Minutos min, comprobación cada 30 s"
    "Salida     : $Salida"
    "mkw.ini durante la prueba:"; $nuevo | ForEach-Object { "  $_" }
    return
}
if (-not (Test-Path $exe)) { throw "No encuentro $exe" }

Get-Process mkw -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3
Set-Content $ini -Value $nuevo -Encoding ASCII
"inicio $(Get-Date -f HH:mm:ss) $Carpeta | $($Extra -join ', ')" | Set-Content $Salida
$t0 = Get-Date
try {
    Start-Process $exe -ArgumentList '--play' -WorkingDirectory $Carpeta | Out-Null
    $avisos = 0
    while (((Get-Date) - $t0).TotalMinutes -lt $Minutos) {
        Start-Sleep 30
        $p = Get-Process mkw -ErrorAction SilentlyContinue
        $fence = @(Select-String -Path $log -Pattern 'fence wait .* gave up' -ErrorAction SilentlyContinue).Count
        $ft = (Select-String -Path $log -Pattern 'frametime: 60 s' -ErrorAction SilentlyContinue | Select-Object -Last 1).Line
        $fatal = (Select-String -Path $log -Pattern 'FATAL|device fault|device lost' -ErrorAction SilentlyContinue | Select-Object -Last 1).Line
        $gpu = ''
        if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
            $gpu = (nvidia-smi --query-gpu=memory.used,utilization.gpu --format=csv,noheader,nounits) -replace ' ', ''
        }
        '{0} vivo={1} fence_gave_up={2} gpu={3} | {4} | {5}' -f (Get-Date -f HH:mm:ss), [bool]$p, $fence, $gpu, $ft, $fatal |
            Add-Content $Salida
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'nvlddmkm'; StartTime = $t0 } -ErrorAction SilentlyContinue)
        if ($ev.Count) {
            $avisos++
            $ev | Select-Object -First 12 | ForEach-Object {
                '  nvlddmkm {0} id={1} {2}' -f $_.TimeCreated.ToString('HH:mm:ss.fff'), $_.Id, (($_.Message -replace '\s+', ' ') -replace '^(.{0,160}).*', '$1')
            } | Add-Content $Salida
        }
        if (-not $p -or $fatal -or $avisos -ge 2) { 'CUELGUE o cierre detectado' | Add-Content $Salida; break }
    }
}
finally {
    Get-Process mkw -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 2
    Set-Content $ini -Value $orig -Encoding ASCII
    "fin $(Get-Date -f HH:mm:ss), $([int]((Get-Date) - $t0).TotalMinutes) min" | Add-Content $Salida
    Get-Content $Salida
}
