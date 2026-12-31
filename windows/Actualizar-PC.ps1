#Requires -Version 5.1
<#
    Actualizar-PC.ps1
    Actualiza Windows, el antivirus incluido, los drivers, Office y las aplicaciones instaladas.
    No usa módulos de terceros: solo componentes de Windows
    (API de Windows Update, Update-MpSignature, winget y el cliente de Office).
    Uso: doble clic en "ACTUALIZAR MI PC.bat", que pide permisos de administrador.
    -SoloRevisar : muestra qué falta, sin instalar nada.
    -Automatico  : lo usa la tarea semanal. No pregunta nada y nunca reinicia.
#>
param([switch]$SoloRevisar, [switch]$Automatico)

$Version = '0.4.0'
$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

$resumen = [System.Collections.Generic.List[string]]::new()
function Paso($texto)  { Write-Host "`n=== $texto ===" -ForegroundColor Cyan }
function Ok($texto)    { Write-Host "  [OK] $texto" -ForegroundColor Green;   $resumen.Add("[OK]     $texto") }
function Aviso($texto) { Write-Host "  [AVISO] $texto" -ForegroundColor Yellow; $resumen.Add("[AVISO]  $texto") }
function Falla($texto) { Write-Host "  [ERROR] $texto" -ForegroundColor Red;   $resumen.Add("[ERROR]  $texto") }

# ---------- Verificar administrador ----------
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    Write-Host 'Este programa necesita permisos de administrador. Ciérrelo y use "ACTUALIZAR MI PC.bat".' -ForegroundColor Red
    if (-not $Automatico) { Read-Host 'Presione ENTER para salir' | Out-Null }
    exit 1
}

# ---------- Registro: en el Escritorio o, si corre solo, junto al programa ----------
$carpetaLog = $(if ($Automatico) { Join-Path $PSScriptRoot 'registros' } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'Registro actualizaciones' })
New-Item -ItemType Directory -Path $carpetaLog -Force | Out-Null
$log = Join-Path $carpetaLog ('Actualizacion_{0}.txt' -f (Get-Date -Format 'yyyy-MM-dd_HH-mm'))
if ($Automatico) {   # guarda los últimos 12
    Get-ChildItem -LiteralPath $carpetaLog -Filter 'Actualizacion_*.txt' | Sort-Object Name -Descending | Select-Object -Skip 11 | Remove-Item -Force
}
Start-Transcript -Path $log -Force | Out-Null

Write-Host ''
Write-Host '==========================================================' -ForegroundColor White
if ($SoloRevisar) { Write-Host '   REVISANDO SU COMPUTADORA (no se instala nada)' -ForegroundColor White }
else {
    Write-Host '   ACTUALIZANDO SU COMPUTADORA - NO LA APAGUE' -ForegroundColor White
    Write-Host '   Puede tardar entre 10 minutos y 1 hora.' -ForegroundColor White
}
Write-Host '==========================================================' -ForegroundColor White

Write-Host "  Versión $Version. Las nuevas salen en github.com/ricardovargasa2788/actualizar-equipos/releases"

# Evitar que la PC se suspenda mientras corre
try {
    Add-Type -Namespace Win32 -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);' -ErrorAction Stop
    [Win32.Power]::SetThreadExecutionState([uint32]2147483649) | Out-Null   # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
} catch { }

# ---------- 1. Versión de Windows ----------
Paso '1/6 Versión de Windows'
$soporte = $null
try {
    $cv     = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build  = [int]$cv.CurrentBuildNumber
    $nombre = $(if ($build -ge 22000) { 'Windows 11' } else { 'Windows 10' })
    Write-Host "  $nombre $($cv.EditionID), versión $($cv.DisplayVersion) (compilación $build.$($cv.UBR))"
    $soporte = & (Join-Path $PSScriptRoot 'Soporte-Windows.ps1') -Compilacion $build -Edicion $cv.EditionID
    if ($soporte.Estado -eq 'bien') { Ok "$nombre $($cv.DisplayVersion): $($soporte.Texto)" }
    else { Aviso "$nombre $($cv.DisplayVersion): $($soporte.Texto)" }
    if ($soporte.Pasos.Count) {
        Write-Host "`n  Qué hacer:" -ForegroundColor Yellow
        for ($i = 0; $i -lt $soporte.Pasos.Count; $i++) { Write-Host "    $($i + 1). $($soporte.Pasos[$i])" }
    }
} catch { Falla "No se pudo leer la versión de Windows: $($_.Exception.Message)" }

# ---------- 2. Antivirus ----------
Paso '2/6 Antivirus'
try {
    if (Get-Command Update-MpSignature -ErrorAction SilentlyContinue) {
        if (-not $SoloRevisar) { Update-MpSignature -ErrorAction Stop }
        $st = Get-MpComputerStatus -ErrorAction Stop
        if ($st.RealTimeProtectionEnabled) { Ok "Antivirus de Windows activo. Definiciones: $($st.AntivirusSignatureLastUpdated)." }
        else { Aviso 'El antivirus de Windows no está activo. Si usa otro, revise que esté al día.' }
    } else { Aviso 'No se encontró el antivirus de Windows. Si usa otro, actualícelo desde su programa.' }
} catch { Aviso "No se pudo revisar el antivirus de Windows (es normal si usa otro): $($_.Exception.Message)" }

# ---------- 3. Windows Update ----------
Paso '3/6 Actualizaciones de Windows (lo más largo)'
$requiereReinicio = $false
try {
    $muId = '7971f918-a847-4430-9279-4a52d1efe18d'    # Microsoft Update: también otros productos de Microsoft
    if (-not $SoloRevisar) {
        $sm = New-Object -ComObject Microsoft.Update.ServiceManager
        try { $sm.AddService2($muId, 7, '') | Out-Null } catch { }
    }
    $sesion = New-Object -ComObject Microsoft.Update.Session
    $sesion.ClientApplicationID = 'ActualizarPC'

    for ($ronda = 1; $ronda -le 3; $ronda++) {
        Write-Host "  Ronda ${ronda}: buscando..."
        $buscador = $sesion.CreateUpdateSearcher()
        $filtro   = "IsInstalled=0 and IsHidden=0 and Type='Software'"
        try {
            $buscador.ServerSelection = 3; $buscador.ServiceID = $muId
            $resultado = $buscador.Search($filtro)
        } catch {
            $buscador = $sesion.CreateUpdateSearcher()     # si Microsoft Update falla, solo Windows Update
            $resultado = $buscador.Search($filtro)
        }

        $pendientes = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $resultado.Updates) {
            if ($u.BrowseOnly) { continue }                # omite las vistas previas opcionales
            Write-Host "    - $($u.Title)"
            if (-not $SoloRevisar -and -not $u.EulaAccepted) { $u.AcceptEula() }
            [void]$pendientes.Add($u)
        }
        if ($pendientes.Count -eq 0) { Ok 'Windows está al día.'; break }
        if ($SoloRevisar) { Aviso "Faltan $($pendientes.Count) actualización(es) de Windows."; break }

        Write-Host "  Descargando $($pendientes.Count)..."
        $descarga = $sesion.CreateUpdateDownloader()
        $descarga.Updates = $pendientes
        [void]$descarga.Download()

        $listas = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $pendientes) { if ($u.IsDownloaded) { [void]$listas.Add($u) } }
        if ($listas.Count -eq 0) { Falla 'No se pudo descargar ninguna actualización. Revise su internet.'; break }

        Write-Host "  Instalando $($listas.Count)..."
        $instalador = $sesion.CreateUpdateInstaller()
        $instalador.Updates = $listas
        $res = $instalador.Install()
        for ($i = 0; $i -lt $listas.Count; $i++) {
            $codigo = $res.GetUpdateResult($i).ResultCode   # 2 = bien, 3 = con avisos, 4 = falló, 5 = cancelada
            $titulo = $listas.Item($i).Title
            if ($codigo -eq 2 -or $codigo -eq 3) { Ok "Instalada: $titulo" } else { Falla "Falló: $titulo (código $codigo)" }
        }
        if ($res.RebootRequired) { $requiereReinicio = $true; break }
    }
} catch { Falla "Windows Update falló: $($_.Exception.Message). Use Configuración > Windows Update." }

# ---------- 4. Drivers ----------
Paso '4/6 Drivers'
$fuentes = @()
try {
    # Windows Update entrega drivers que el fabricante envía a Microsoft. Los opcionales pueden traer
    # problemas en algunos equipos, así que se preguntan. El firmware y la BIOS nunca se tocan aquí.
    if (-not $sesion) { throw 'Windows Update no está disponible' }
    $buscador = $sesion.CreateUpdateSearcher()
    $todos    = @($buscador.Search("IsInstalled=0 and IsHidden=0 and Type='Driver'").Updates)
    $firmware = @($todos | Where-Object { "$($_.DriverClass)" -match 'firmware' -or $_.Title -match 'firmware|\bBIOS\b' })
    $normales = @($todos | Where-Object { $firmware -notcontains $_ -and -not $_.BrowseOnly })
    $opcion   = @($todos | Where-Object { $firmware -notcontains $_ -and $_.BrowseOnly })
    foreach ($u in $normales) { Write-Host "    - $($u.Title)" }
    foreach ($u in $opcion)   { Write-Host "    - (opcional) $($u.Title)" }

    if (-not $todos.Count) { Ok 'Windows Update no tiene drivers pendientes.' }
    elseif ($SoloRevisar) { Aviso "Drivers pendientes en Windows Update: $($normales.Count) recomendado(s) y $($opcion.Count) opcional(es)." }
    else {
        $instalar = $normales
        if ($opcion.Count) {
            if ($Automatico) { Write-Host "  $($opcion.Count) opcional(es) sin instalar. Para elegirlos, abra ACTUALIZAR MI PC." }
            elseif ((Read-Host '  Los opcionales sirven si algo falla. ¿Instalarlos también? Escriba S para sí (ENTER = no)') -match '^\s*[sS]') { $instalar = $normales + $opcion }
        }
        if ($instalar.Count) {
            $instalador = $sesion.CreateUpdateInstaller()
            if ($instalador.RebootRequiredBeforeInstallation) { $requiereReinicio = $true; Aviso 'Faltan drivers. Reinicie y ejecute este programa otra vez.' }
            else {
                try {
                    Checkpoint-Computer -Description 'Antes de actualizar drivers' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction Stop -WarningAction Stop
                    Ok 'Punto de restauración creado, por si un driver da problemas.'
                } catch { Aviso 'No se creó un punto de restauración nuevo: está apagado o ya hubo uno en las últimas 24 horas.' }
                $lista = New-Object -ComObject Microsoft.Update.UpdateColl
                foreach ($u in $instalar) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$lista.Add($u) }
                Write-Host "  Descargando e instalando $($lista.Count)... La pantalla puede parpadear o la red cortarse un momento."
                $descarga = $sesion.CreateUpdateDownloader(); $descarga.Updates = $lista; [void]$descarga.Download()
                $listos = New-Object -ComObject Microsoft.Update.UpdateColl
                foreach ($u in $instalar) { if ($u.IsDownloaded) { [void]$listos.Add($u) } else { Falla "No se descargó el driver: $($u.Title)" } }
                if ($listos.Count) {
                    $instalador.Updates = $listos
                    $res = $instalador.Install()
                    for ($i = 0; $i -lt $listos.Count; $i++) {
                        $codigo = $res.GetUpdateResult($i).ResultCode; $titulo = $listos.Item($i).Title
                        if ($codigo -eq 2 -or $codigo -eq 3) { Ok "Driver instalado: $titulo" } else { Falla "Falló el driver: $titulo (código $codigo)" }
                    }
                    if ($res.RebootRequired) { $requiereReinicio = $true }
                }
            }
        } elseif ($opcion.Count) { Ok 'No hay drivers recomendados pendientes, solo opcionales.' }
    }
    if ($firmware.Count) { Aviso "Hay $($firmware.Count) actualización(es) de BIOS o firmware. No se instalan aquí: hágalo desde Windows Update, con el cargador conectado y su respaldo." }
} catch { Aviso "No se pudieron revisar los drivers en Windows Update: $($_.Exception.Message)" }
try { $fuentes = @(& (Join-Path $PSScriptRoot 'Revisar-Drivers.ps1') -Breve) } catch { Aviso "No se pudieron detectar los componentes: $($_.Exception.Message)" }

# ---------- 5. Office ----------
Paso '5/6 Microsoft Office'
$c2r = Join-Path $env:CommonProgramFiles 'microsoft shared\ClickToRun\OfficeC2RClient.exe'
if (-not (Test-Path -LiteralPath $c2r)) { Write-Host '  No está instalado o usa la versión de la Tienda. Se omite.' }
elseif ($SoloRevisar) { Write-Host '  Está instalado. Se actualiza con ACTUALIZAR MI PC.' }
else {
    try {
        Start-Process -FilePath $c2r -ArgumentList '/update user displaylevel=false forceappshutdown=false' -ErrorAction Stop
        Ok 'Office: actualización iniciada. Si tiene Word o Excel abiertos, se aplica al cerrarlos.'
    } catch { Aviso "No se pudo iniciar la actualización de Office: $($_.Exception.Message)" }
}

# ---------- 6. Programas ----------
Paso '6/6 Programas (navegadores, lectores PDF y otros)'
$cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $cmd) { Aviso 'winget no está instalado. Instale "Instalador de aplicación" desde Microsoft Store.' }
elseif ($SoloRevisar) {
    $salida = @(& $cmd.Source upgrade --accept-source-agreements --disable-interactivity)
    $salida | Out-Host
    # El texto de winget cambia con el idioma; la última columna, no.
    $n = @($salida | Where-Object { $_ -match '\s(winget|msstore)\s*$' }).Count
    if ($n) { Aviso "Programas con actualización: $n." } else { Ok 'Programas: winget no muestra actualizaciones pendientes.' }
}
else {
    & $cmd.Source upgrade --all --silent --accept-source-agreements --accept-package-agreements --disable-interactivity
    if ($LASTEXITCODE -eq 0) { Ok 'Programas revisados con winget.' }
    else { Aviso "winget terminó con código ${LASTEXITCODE}. Algún programa no se pudo actualizar; vea el registro." }
}

# ---------- Juegos de Xbox y Microsoft Store (opcional, solo en la tarea semanal) ----------
if ($Automatico) {
    $opciones = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'opciones.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($opciones.Juegos) {
        Paso 'Opcional: Xbox y Microsoft Store'
        try {
            $libre = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop).FreeSpace
            if ($libre -lt $opciones.MinimoGB * 1GB) { Aviso "Quedan menos de $($opciones.MinimoGB) GB en ${env:SystemDrive}. No se buscaron juegos." }
            else {
                $res = Get-CimInstance -Namespace 'root\cimv2\mdm\dmmap' -ClassName 'MDM_EnterpriseModernAppManagement_AppManagement01' -ErrorAction Stop |
                    Invoke-CimMethod -MethodName UpdateScanMethod -ErrorAction Stop
                if ($res.ReturnValue -eq 0) { Ok 'Microsoft Store: búsqueda iniciada. Descarga en segundo plano.' }
                else { Aviso "Microsoft Store respondió con código $($res.ReturnValue)." }
            }
        } catch { Aviso "No se pudo pedir la búsqueda a Microsoft Store: $($_.Exception.Message)" }
    }
}

# ---------- Resumen ----------
try { [Win32.Power]::SetThreadExecutionState([uint32]2147483648) | Out-Null } catch { }
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $requiereReinicio = $true }

Write-Host "`n==================== RESUMEN ====================" -ForegroundColor White
foreach ($linea in $resumen) {
    $color = $(if ($linea.StartsWith('[OK]')) { 'Green' } elseif ($linea.StartsWith('[AVISO]')) { 'Yellow' } else { 'Red' })
    Write-Host $linea -ForegroundColor $color
}
Write-Host "`nRegistro: $log"
Stop-Transcript | Out-Null

if ($Automatico) {
    # El aviso y las tiendas de juegos van en otra tarea, sin permisos de administrador.
    @{ Reiniciar = $requiereReinicio; Errores = @($resumen | Where-Object { $_.StartsWith('[ERROR]') }).Count; Registro = $log; SinSoporte = ($soporte.Estado -eq 'vencido') } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'estado.json') -Encoding UTF8
    Start-ScheduledTask -TaskName 'Actualizar equipo - avisos y juegos'
    exit 0
}

if ($soporte.Pagina -and (Read-Host "`nSu Windows necesita una versión más nueva. ¿Abrir la página de Microsoft para instalar Windows 11? Escriba S para sí (ENTER = no)") -match '^\s*[sS]') {
    Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList $soporte.Pagina
}
# explorer.exe abre el navegador como usuario normal, no como administrador.
if (-not $SoloRevisar -and $fuentes.Count -and (Read-Host "`nWindows Update no siempre tiene el driver más nuevo. ¿Abrir las páginas oficiales de su equipo? Escriba S para sí (ENTER = no)") -match '^\s*[sS]') {
    foreach ($f in $fuentes) { Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList $f.Url }
}

if ($requiereReinicio) {
    Write-Host "`nLA COMPUTADORA NECESITA REINICIARSE para terminar." -ForegroundColor Yellow
    Write-Host 'Después, ejecute este programa otra vez hasta que diga "Windows está al día".' -ForegroundColor Yellow
    if (-not $SoloRevisar) {
        $r = Read-Host 'Guarde su trabajo. Escriba S y ENTER para reiniciar ahora, o solo ENTER para hacerlo después'
        if ($r -match '^[sS]') { Restart-Computer }
        exit 0
    }
}
Read-Host "`nPresione ENTER para cerrar" | Out-Null
