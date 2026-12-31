# Prueba los drivers con un Windows imitado. No instala ni cambia nada. Uso: pwsh -File pruebas/Probar-Drivers.ps1
$ErrorActionPreference = 'Stop'
$win = Join-Path (Split-Path $PSScriptRoot) 'windows'
$tmp = Join-Path ([IO.Path]::GetTempPath()) "drivers-$PID"; $null = New-Item -ItemType Directory $tmp
$global:Fallas = 0; $global:W = $null
$env:SystemRoot = 'C:\Windows'; $env:CommonProgramFiles = 'C:\cpf'; $env:SystemDrive = 'C:'
function Comprobar($que, $bien) { if ($bien) { "ok     $que" } else { $global:Fallas++; "FALLA  $que" } }
function Nuevo { $global:W = @{ Resp = ''; Preguntas = @(); Abiertos = @(); Drivers = @(); Instalados = @(); Antes = $false; Punto = $true; Codigo = 2; Cim = @{} } }
function D($t, [switch]$Op, $Clase = 'Net', $Baja = $true) { [pscustomobject]@{ Title = $t; BrowseOnly = [bool]$Op; EulaAccepted = $true; IsDownloaded = $Baja; DriverClass = $Clase } }
class Lista : System.Collections.ArrayList { [object] Item([int]$i) { return $this[$i] } }

function Read-Host($t) { $W.Preguntas += "$t"; $W.Resp }
function Get-CimInstance { param([Parameter(Position = 0)]$ClassName, $Filter) $W.Cim[$ClassName] }
function Start-Process { param($FilePath, $ArgumentList) $W.Abiertos += "$ArgumentList" }
function Checkpoint-Computer { param($Description, $RestorePointType, $ErrorAction, $WarningAction) if (-not $W.Punto) { throw 'apagado' }; $W.PuntoHecho = $true }
function Start-Transcript { }; function Stop-Transcript { }; function Get-Command { }; function Restart-Computer { $W.Reinicio = $true }
function Start-ScheduledTask { }
function Join-Path { param([Parameter(Position = 0)]$Path, [Parameter(Position = 1)]$ChildPath) if ($Path -match '^C:') { "$Path\$ChildPath" } elseif (-not $Path) { "$tmp/$ChildPath" } else { "$Path/$ChildPath" } }
function Test-Path { $false }
function New-Object { param($ComObject)
    if ($ComObject -like '*UpdateColl') { return , ([Lista]::new()) }
    $o = [pscustomobject]@{ ClientApplicationID = '' }
    $o | Add-Member ScriptMethod AddService2 { 0 }
    $o | Add-Member ScriptMethod CreateUpdateSearcher { $b = [pscustomobject]@{ ServerSelection = 0; ServiceID = '' }; $b | Add-Member ScriptMethod Search { param($f) [pscustomobject]@{ Updates = @($(if ($f -like "*'Driver'*") { $W.Drivers })) } }; $b }
    $o | Add-Member ScriptMethod CreateUpdateDownloader { $b = [pscustomobject]@{ Updates = 0 }; $b | Add-Member ScriptMethod Download { 0 }; $b }
    $o | Add-Member ScriptMethod CreateUpdateInstaller { $b = [pscustomobject]@{ Updates = 0; RebootRequiredBeforeInstallation = $W.Antes }
        $b | Add-Member ScriptMethod Install { $W.Instalados = @($this.Updates | ForEach-Object Title); $z = [pscustomobject]@{ RebootRequired = $false }; $z | Add-Member ScriptMethod GetUpdateResult { [pscustomobject]@{ ResultCode = $W.Codigo } }; $z }; $b }
    $o }

# Copia sin la revisión de administrador ni la llamada a Win32, que solo existen en Windows
$src = [IO.File]::ReadAllText("$win/Actualizar-PC.ps1")
$src = [regex]::Replace($src, '(?s)\$esAdmin = .*?\.IsInRole\(.*?\)\r?\n', "`$esAdmin = `$true`r`n")
$src = [regex]::Replace($src, '(?s)try \{\s+Add-Type.*?\} catch \{ \}', '')
[IO.File]::WriteAllText("$tmp/Actualizar-PC.ps1", $src); Copy-Item "$win/Revisar-Drivers.ps1", "$win/Soporte-Windows.ps1" $tmp
'{"Juegos":false,"MinimoGB":50}' | Set-Content "$tmp/opciones.json"
function Correr($p) { (& "$tmp/Actualizar-PC.ps1" @p *>&1 | Out-String -Width 400) }

try {
    $lote = @((D 'Intel - net - 23'), (D 'Realtek - MEDIA - 6' -Op), (D 'Dell - Firmware - 1.9' -Clase 'Firmware'))
    Nuevo; $W.Drivers = $lote; $r = Correr @{}
    Comprobar 'ENTER: instala el recomendado, no el opcional ni el firmware' (($W.Instalados -join ',') -eq 'Intel - net - 23')
    Comprobar 'Crea un punto de restauración antes' $W.PuntoHecho
    Comprobar 'Avisa del firmware' ($r -like '*1 actualización(es) de BIOS o firmware*')
    Nuevo; $W.Drivers = $lote; $W.Resp = 's'; $r = Correr @{}
    Comprobar 'Con S instala también el opcional, nunca el firmware' (($W.Instalados -join ',') -eq 'Intel - net - 23,Realtek - MEDIA - 6')
    Nuevo; $W.Drivers = $lote; $W.Resp = 's'; $r = Correr @{ Automatico = $true }
    Comprobar 'Automático: solo recomendados, sin preguntar ni abrir páginas' (($W.Instalados -join ',') -eq 'Intel - net - 23' -and -not $W.Preguntas -and -not $W.Abiertos)
    Nuevo; $W.Drivers = $lote; $r = Correr @{ SoloRevisar = $true }
    Comprobar 'Solo revisar: informa y no instala' ($r -like '*1 recomendado(s) y 1 opcional(es)*' -and -not $W.Instalados -and -not $W.PuntoHecho)
    Nuevo; $W.Drivers = $lote; $W.Antes = $true; $r = Correr @{}
    Comprobar 'Si falta reiniciar, no instala' ($r -like '*Reinicie y ejecute*' -and -not $W.Instalados)
    Nuevo; $W.Drivers = $lote; $W.Punto = $false; $r = Correr @{}
    Comprobar 'Sin punto de restauración: avisa y sigue' ($r -like '*No se creó un punto*' -and $W.Instalados)
    Nuevo; $W.Drivers = $lote; $W.Codigo = 4; $r = Correr @{}; Comprobar 'Informa si un driver falla' ($r -like '*Falló el driver: Intel*')
    Nuevo; $W.Drivers = @((D 'Roto' -Baja $false)); $r = Correr @{}; Comprobar 'Informa si no se descarga' ($r -like '*No se descargó el driver: Roto*' -and -not $W.Instalados)
    Nuevo; $r = Correr @{}; Comprobar 'Sin pendientes' ($r -like '*no tiene drivers pendientes*')

    # --- Detección
    function Equipo($f, $m, $placa, $cpu, $gpu) { Nuevo; $W.Cim = @{ Win32_ComputerSystem = @{ Manufacturer = $f; Model = $m }; Win32_BaseBoard = @{ Manufacturer = $placa; Product = 'B650M' }; Win32_Processor = @{ Manufacturer = $cpu; Name = 'x' }; Win32_VideoController = @(@{ Name = $gpu }) } }
    function Fuentes { (@(& "$tmp/Revisar-Drivers.ps1" -Breve 6>$null) | ForEach-Object Nombre) -join ',' }
    foreach ($c in @('Dell Inc.', 'GenuineIntel', 'NVIDIA GeForce RTX 4060', 'Dell,NVIDIA,Intel'), @('HP', 'AuthenticAMD', 'AMD Radeon(TM) Graphics', 'HP,AMD'), @('LENOVO', 'GenuineIntel', 'Intel(R) UHD Graphics', 'Lenovo,Intel'), @('ASUSTeK COMPUTER INC.', 'AuthenticAMD', 'NVIDIA GeForce', 'ASUS,NVIDIA,AMD'), @('Acer', 'GenuineIntel', 'x', 'Acer,Intel'), @('Micro-Star International Co., Ltd.', 'GenuineIntel', 'x', 'MSI,Intel'), @('SAMSUNG ELECTRONICS CO., LTD.', 'GenuineIntel', 'x', 'Samsung,Intel'), @('Marca Rara', 'x', 'x', '')) {
        Equipo $c[0] 'Modelo' 'x' $c[1] $c[2]; $f = Fuentes; Comprobar "$($c[0]): $f" ($f -eq $c[3])
    }
    foreach ($x in 'System manufacturer', 'To Be Filled By O.E.M.', '') { Equipo $x 'x' 'Gigabyte Technology Co., Ltd.' 'AuthenticAMD' 'x'; Comprobar "PC armada ('$x'): usa la tarjeta madre" ((Fuentes) -eq 'Gigabyte,AMD') }
    Nuevo; $r = & "$tmp/Revisar-Drivers.ps1" *>&1 | Out-String; Comprobar 'Si Windows no entrega los datos, lo dice' ($r -like '*No se pudo leer qué equipo es*' -and -not $W.Abiertos)
    # Caso real: PC de escritorio con tarjeta madre Gigabyte
    Equipo 'Gigabyte Technology Co., Ltd.' 'B650M' 'Gigabyte Technology Co., Ltd.' 'AuthenticAMD' 'AMD Radeon RX'
    $W.Cim.Win32_PnPSignedDriver = @([pscustomobject]@{ DeviceName = 'NordLynx Tunnel'; DeviceClass = 'NET'; DriverProviderName = 'WireGuard LLC'; DriverVersion = '0.10'; DriverDate = $null })
    $r = & "$tmp/Revisar-Drivers.ps1" *>&1 | Out-String -Width 300
    Comprobar 'Escritorio: dice tarjeta madre, sin consejo de portátil ni VPN' ($r -like '*Tarjeta madre: Gigabyte*' -and $r -notlike '*portátil*' -and $r -notlike '*NordLynx*')
    $W.Cim.Win32_ComputerSystem.PCSystemType = 2; $r = & "$tmp/Revisar-Drivers.ps1" *>&1 | Out-String -Width 300
    Comprobar 'Portátil: da el consejo' ($r -like '*Computadora: Gigabyte*' -and $r -like '*Como es una portátil*')
    Equipo 'HP' 'Pavilion' 'HP' 'x' 'x'
    $W.Cim.Win32_PnPSignedDriver = @([pscustomobject]@{ DeviceName = 'Intel(R) Wi-Fi 6'; DeviceClass = 'NET'; DriverProviderName = 'Intel'; DriverVersion = '22.1'; DriverDate = [datetime]'2024-03-05' }, [pscustomobject]@{ DeviceName = 'WAN Miniport'; DeviceClass = 'NET'; DriverProviderName = 'Microsoft'; DriverVersion = '1'; DriverDate = $null }, [pscustomobject]@{ DeviceName = 'Tailscale Tunnel'; DeviceClass = 'NET'; DriverProviderName = 'WireGuard'; DriverVersion = '1'; DriverDate = $null })
    $W.Cim.Win32_PnPEntity = @([pscustomobject]@{ Name = 'Lector de tarjetas'; ConfigManagerErrorCode = 28 }, [pscustomobject]@{ Name = 'Cámara'; ConfigManagerErrorCode = 22 }, [pscustomobject]@{ Name = 'Bien'; ConfigManagerErrorCode = 0 })
    $W.Resp = 's'; $r = & "$tmp/Revisar-Drivers.ps1" *>&1 | Out-String -Width 300
    Comprobar 'Lista el driver real y omite genéricos y virtuales' ($r -like '*Wi-Fi 6 | 22.1 | 2024-03-05*' -and $r -notlike '*Miniport*' -and $r -notlike '*Tailscale*')
    Comprobar 'Señala el dispositivo sin driver, no el desactivado' ($r -like '*Lector de tarjetas: le falta el driver*' -and $r -notlike '*Cámara*')
    Comprobar 'Con S abre solo páginas oficiales' (($W.Abiertos -join ' ') -eq 'https://support.hp.com/drivers https://www.intel.com/content/www/us/en/support/detect.html')
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
"`nFallas: $global:Fallas"; exit $global:Fallas
