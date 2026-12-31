#Requires -Version 5.1
<#
    Revisar-Drivers.ps1
    Detecta la marca del equipo y sus componentes, muestra sus drivers y dice de qué página oficial bajarlos.
    No descarga ni instala nada, y no envía datos del equipo. No necesita administrador.
    -Breve : lo usa Actualizar-PC.ps1. Muestra lo mismo, pero no pregunta; devuelve las fuentes.
#>
param([switch]$Breve)

# Solo páginas del fabricante. Revisadas el 2026-12-31.
$Marcas = @(
    @{ Es = 'Dell|Alienware';      Nombre = 'Dell';     Programa = 'SupportAssist';        Url = 'https://www.dell.com/support/home' }
    @{ Es = '^HP|Hewlett';         Nombre = 'HP';       Programa = 'HP Support Assistant'; Url = 'https://support.hp.com/drivers' }
    @{ Es = 'Lenovo';              Nombre = 'Lenovo';   Programa = 'Lenovo Vantage';       Url = 'https://pcsupport.lenovo.com/' }
    @{ Es = 'ASUS';                Nombre = 'ASUS';     Programa = 'MyASUS';               Url = 'https://www.asus.com/support/download-center/' }
    @{ Es = '^Acer|Gateway|Packard Bell'; Nombre = 'Acer'; Programa = '';                  Url = 'https://www.acer.com/us-en/support/drivers-and-manuals' }
    @{ Es = 'Micro-Star|^MSI';     Nombre = 'MSI';      Programa = '';                     Url = 'https://www.msi.com/support/download' }
    @{ Es = 'Gigabyte';            Nombre = 'Gigabyte'; Programa = '';                     Url = 'https://www.gigabyte.com/Support/Consumer/Download' }
    @{ Es = 'ASRock';              Nombre = 'ASRock';   Programa = '';                     Url = 'https://www.asrock.com/support/index.asp' }
    @{ Es = 'Samsung';             Nombre = 'Samsung';  Programa = '';                     Url = 'https://www.samsung.com/us/support/downloads/' }
)
$Componentes = @(
    @{ Es = 'NVIDIA';              Nombre = 'NVIDIA';   Programa = 'NVIDIA App';                       Url = 'https://www.nvidia.com/en-us/software/nvidia-app/' }
    @{ Es = '\bAMD\b|Radeon|Advanced Micro|AuthenticAMD'; Nombre = 'AMD'; Programa = 'detector automático de AMD'; Url = 'https://www.amd.com/en/support/download/drivers.html' }
    @{ Es = 'Intel';               Nombre = 'Intel';    Programa = 'Intel Driver & Support Assistant'; Url = 'https://www.intel.com/content/www/us/en/support/detect.html' }
)
function Leer($Clase) { try { @(Get-CimInstance $Clase -ErrorAction Stop) } catch { @() } }
function Limpio($t) { "$t".Trim() }

$fuentes = [System.Collections.Generic.List[object]]::new()
$pc    = Leer Win32_ComputerSystem | Select-Object -First 1
$placa = Leer Win32_BaseBoard      | Select-Object -First 1
$bios  = Leer Win32_BIOS           | Select-Object -First 1

$portatil = $pc -and $pc.PCSystemType -eq 2

# En una PC armada por piezas, el "fabricante" es un texto de relleno: manda la tarjeta madre.
$armada = -not $pc -or "$($pc.Manufacturer)" -match 'O\.E\.M|System manufacturer|Default string|^\s*$' -or
    (-not $portatil -and $placa -and "$($pc.Model)".Trim() -and (Limpio $pc.Model) -eq (Limpio $placa.Product))
$marca  = Limpio $(if ($armada) { $placa.Manufacturer } else { $pc.Manufacturer })
$modelo = Limpio $(if ($armada) { $placa.Product } else { $pc.Model })
if (-not $armada -and $pc.Manufacturer -match 'Lenovo') {      # Lenovo guarda el nombre comercial en otro lugar
    $n = Leer Win32_ComputerSystemProduct | Select-Object -First 1
    if ($n.Version) { $modelo = "$(Limpio $n.Version) ($modelo)" }
}
Write-Host "  $(if ($armada) { 'Tarjeta madre' } else { 'Computadora' }): $marca $modelo"
if ($bios) {
    $f = $(if ($bios.ReleaseDate) { ', del ' + ([datetime]$bios.ReleaseDate).ToString('yyyy-MM-dd') })
    Write-Host "  BIOS: $(Limpio $bios.SMBIOSBIOSVersion)$f. Este programa no la actualiza."
}

# Drivers de los componentes que más importan, sin los genéricos de Windows ni los virtuales
$tipos = @{ DISPLAY = 'Gráficos'; NET = 'Red'; MEDIA = 'Audio'; BLUETOOTH = 'Bluetooth' }
$drivers = @(Leer Win32_PnPSignedDriver | Where-Object {
        $_.DeviceName -and $_.DeviceClass -and $tipos.ContainsKey("$($_.DeviceClass)".ToUpperInvariant()) -and
        "$($_.DriverProviderName)" -ne 'Microsoft' -and $_.DeviceName -notmatch 'virtual|vpn|tap-|tunnel|nordlynx|wireguard|wintun|tailscale|hyper-v'
    } | Sort-Object DeviceClass, DeviceName -Unique)
if ($drivers.Count) {
    Write-Host "`n  Drivers instalados:"
    foreach ($d in $drivers) {
        $f = $(if ($d.DriverDate) { ([datetime]$d.DriverDate).ToString('yyyy-MM-dd') } else { 'sin fecha' })
        Write-Host ('    {0,-10} {1} | {2} | {3}' -f $tipos["$($d.DeviceClass)".ToUpperInvariant()], (Limpio $d.DeviceName), $d.DriverVersion, $f)
    }
}

# Dispositivos con problema. 22 = desactivado a propósito, 45 = desconectado.
foreach ($x in (Leer Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -notin 22, 45 })) {
    $q = $(if ($x.ConfigManagerErrorCode -eq 28) { 'le falta el driver' } else { "tiene un problema (código $($x.ConfigManagerErrorCode))" })
    Write-Host "  [AVISO] $(if ($x.Name) { $x.Name } else { 'Dispositivo desconocido' }): $q." -ForegroundColor Yellow
}

foreach ($m in $Marcas) { if ($marca -match $m.Es) { $fuentes.Add([pscustomobject]$m); break } }
$texto = (@($drivers.DeviceName) + @(Leer Win32_Processor | ForEach-Object { "$($_.Manufacturer) $($_.Name)" }) + @(Leer Win32_VideoController | ForEach-Object { $_.Name })) -join ' ; '
foreach ($c in $Componentes) { if ($texto -match $c.Es) { $fuentes.Add([pscustomobject]$c) } }

if ($marca -match 'Microsoft') { Write-Host '  Surface recibe sus drivers por Windows Update.' }
elseif (-not $marca) { Write-Host '  No se pudo leer qué equipo es.' -ForegroundColor Yellow }
elseif (-not ($Marcas | Where-Object { $marca -match $_.Es })) { Write-Host '  No reconozco la marca. Busque el modelo en la página de su fabricante.' -ForegroundColor Yellow }
if ($fuentes.Count) {
    Write-Host "`n  Dónde buscar drivers más nuevos, en orden:"
    $i = 0
    foreach ($f in $fuentes) { $i++; Write-Host "    $i. $($f.Nombre)$(if ($f.Programa) { ", con $($f.Programa)" }): $($f.Url)" }
    if ($portatil) { Write-Host '  Como es una portátil, use primero la página de la marca: sus drivers pueden estar adaptados.' }
}
if ($Breve) { return $fuentes }

if ($fuentes.Count -and (Read-Host "`n  ¿Abrir estas páginas oficiales? Escriba S para sí (ENTER = no)") -match '^\s*[sS]') {
    foreach ($f in $fuentes) { Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList $f.Url }
}
$null = Read-Host "`nPresione ENTER para cerrar"
