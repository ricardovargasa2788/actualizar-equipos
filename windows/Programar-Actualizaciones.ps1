#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
    Programar-Actualizaciones.ps1
    Deja una tarea que corre Actualizar-PC.ps1 cada semana. Con -Quitar la elimina.
    Uso: doble clic en "ACTIVAR CADA SEMANA.bat" o "QUITAR CADA SEMANA.bat".
#>
param([switch]$Quitar)
$ErrorActionPreference = 'Stop'

# La tarea corre como administrador. Por eso usa una copia en Archivos de programa:
# ahí otro programa no puede cambiarla sin permiso.
$Destino = Join-Path $env:ProgramFiles 'ActualizarEquipos'
$Tarea   = 'Actualizar equipo cada semana'
$Avisos  = 'Actualizar equipo - avisos y juegos'
$Dias    = [ordered]@{ lunes = 'Monday'; martes = 'Tuesday'; miercoles = 'Wednesday'; jueves = 'Thursday'; viernes = 'Friday'; sabado = 'Saturday'; domingo = 'Sunday' }

function Salir([string]$Texto, [string]$Color, [int]$Codigo) {
    Write-Host "`n$Texto" -ForegroundColor $Color
    $null = Read-Host "`nPresione ENTER para cerrar"
    exit $Codigo
}
function Quitar-Tareas {
    foreach ($t in $Tarea, $Avisos) {
        if (Get-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $t -Confirm:$false }
    }
}

try {
    if ($Quitar) {
        Quitar-Tareas
        if (Test-Path -LiteralPath $Destino) { Remove-Item -LiteralPath $Destino -Recurse -Force }
        Salir 'Listo. La PC ya no se actualiza sola con este programa.' 'Green' 0
    }

    # Si se escribió la clave de otra cuenta, la tarea quedaría en la cuenta equivocada.
    $usuario = "$env:USERDOMAIN\$env:USERNAME"
    $sesion  = (Get-Process -Id $PID).SessionId
    foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='explorer.exe' AND SessionId=$sesion")) {
        $d = Invoke-CimMethod -InputObject $p -MethodName GetOwner
        if ($d.User -and "$($d.Domain)\$($d.User)" -ne $usuario) {
            Salir 'La sesión de Windows es de otra cuenta. Entre con una cuenta de administrador y vuelva a intentar.' 'Red' 1
        }
    }

    Write-Host "`nACTUALIZAR ESTA PC CADA SEMANA`n" -ForegroundColor Cyan
    Write-Host '- Actualiza Windows, el antivirus, los drivers recomendados, Office y los programas.'
    Write-Host '- Nunca reinicia sola: le avisa si hace falta.'
    Write-Host '- Puede cerrar un programa abierto para actualizarlo. Elija una hora en que no la use.'

    do {
        $dia = (Read-Host "`n¿Qué día? (ENTER = domingo)").Trim().ToLowerInvariant().Replace([string][char]0xE9, 'e').Replace([string][char]0xE1, 'a')
        if (-not $dia) { $dia = 'domingo' }
    } until ($Dias.Contains($dia))
    do {
        $h = (Read-Host '¿A qué hora, de 0 a 23? (ENTER = 10 de la mañana)').Trim()
        if (-not $h) { $h = '10' }
    } until ($h -match '^\d{1,2}$' -and [int]$h -le 23)

    Write-Host "`nOPCIONAL: JUEGOS" -ForegroundColor Cyan
    Write-Host 'Abre Steam, Epic y Battle.net, si los tiene, para que actualicen sus juegos, y revisa Xbox y Microsoft Store.'
    Write-Host 'Pueden descargar muchos GB. Las tiendas quedan abiertas.'
    $juegos = (Read-Host '¿Incluir juegos? Escriba S para sí (ENTER = no)') -match '^\s*[sS]'

    Quitar-Tareas
    $null = New-Item -ItemType Directory -Path $Destino -Force
    foreach ($f in 'Actualizar-PC.ps1', 'Soporte-Windows.ps1', 'Revisar-Drivers.ps1', 'Avisos-y-Juegos.ps1') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $Destino -Force }
    @{ Juegos = $juegos; MinimoGB = 50 } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Destino 'opciones.json') -Encoding UTF8

    $ps   = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $base = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"'

    # Solo con la sesión iniciada: winget y las tiendas lo necesitan.
    $accion   = New-ScheduledTaskAction -Execute $ps -Argument (($base -f (Join-Path $Destino 'Actualizar-PC.ps1')) + ' -Automatico')
    $cuando   = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $Dias[$dia] -At ([datetime]::Today.AddHours([int]$h))
    $ajustes  = New-ScheduledTaskSettingsSet -StartWhenAvailable -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 6)
    $admin    = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Highest
    $null = Register-ScheduledTask -TaskName $Tarea -Action $accion -Trigger $cuando -Settings $ajustes -Principal $admin -Description 'Actualiza Windows, el antivirus, Office y los programas.'

    # Sin horario: la abre la tarea anterior al terminar. Corre sin permisos de administrador,
    # para no darles ese permiso a las tiendas de juegos.
    $accion2  = New-ScheduledTaskAction -Execute $ps -Argument ($base -f (Join-Path $Destino 'Avisos-y-Juegos.ps1'))
    $ajustes2 = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 24)
    $normal   = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Limited
    $null = Register-ScheduledTask -TaskName $Avisos -Action $accion2 -Settings $ajustes2 -Principal $normal -Description 'Avisa si hay que reiniciar y abre las tiendas de juegos, si se pidió.'

    if ((Read-Host "`n¿Hacer la primera ahora? Escriba S para sí (ENTER = no)") -match '^\s*[sS]') {
        Start-ScheduledTask -TaskName $Tarea
        Write-Host 'Trabaja en segundo plano y puede tardar hasta una hora. No apague la PC.'
    }
    $texto = $(if ($juegos) { 'con juegos' } else { 'sin juegos' })
    Salir "Listo: cada $dia a las $([int]$h):00, $texto. Si la PC está apagada, lo hace al volver a entrar.`nRegistros: $(Join-Path $Destino 'registros')" 'Green' 0
} catch {
    Salir "No se pudo completar: $($_.Exception.Message)" 'Red' 1
}
