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
$Menu    = Join-Path ([Environment]::GetFolderPath('CommonPrograms')) 'Actualizar equipos'      # en el menú Inicio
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

# Qué buscar en otras tareas, en su comando y en el script que abren
$Actualiza = 'winget(\.exe)?["'']?\s+(upgrade|update)\b', '\bchoco(\.exe)?["'']?\s+(upgrade|update)\b', '\bscoop\s+update\b', 'PSWindowsUpdate|(Install|Get)-WindowsUpdate|Microsoft\.Update\.Session',
    '\b(UsoClient|wuauclt)\b', 'Winget-AutoUpdate|UniGetUI|WingetUI|PatchMyPC', 'Update-MpSignature|OfficeC2RClient'
$Configura = '(Set|Add|Remove)-MpPreference', 'Set-NetFirewallProfile|netsh(\.exe)?\s+advfirewall', '\bpowercfg\b', '\breg(\.exe)?\s+(add|delete|import)\b', '\b(Set|New)-ItemProperty\b[^\r\n]*HK(LM|CU)', '\bSet-Service\b|\bsc(\.exe)?\s+config\b'

function Leer-Inicio([string]$Ruta) {
    # Solo el primer mega: basta para reconocerlo y hay scripts enormes.
    try {
        $f = [IO.File]::Open($Ruta, 'Open', 'Read', 'ReadWrite')
        try { $b = New-Object byte[] ([Math]::Min($f.Length, 1MB)); $n = $f.Read($b, 0, $b.Length); return [Text.Encoding]::UTF8.GetString($b, 0, $n) } finally { $f.Dispose() }
    } catch { return '' }
}
function Buscar-Otras {
    foreach ($x in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        # Las de Windows no se tocan. Tampoco las propias ni las ya desactivadas.
        if ($x.TaskPath -like '\Microsoft\*' -or $x.TaskName -in $Tarea, $Avisos -or "$($x.State)" -eq 'Disabled') { continue }
        $comando = (@($x.Actions) | Where-Object { $_.Execute } | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join ' ; '
        if (-not $comando) { continue }
        $texto = $comando
        foreach ($m in [regex]::Matches([Environment]::ExpandEnvironmentVariables($comando), '(?i)"([^"]+\.(?:ps1|bat|cmd|vbs))"|([^\s"'']+\.(?:ps1|bat|cmd|vbs))\b')) {
            $texto += "`n" + (Leer-Inicio $(if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }))
        }
        $a = [bool]($Actualiza | Where-Object { $texto -match $_ }); $c = [bool]($Configura | Where-Object { $texto -match $_ })
        if ($a -or $c) { [pscustomobject]@{ Tarea = $x; Comando = $comando; Hace = $(if ($a -and $c) { 'actualiza y cambia ajustes' } elseif ($a) { 'actualiza' } else { 'cambia ajustes de Windows' }) } }
    }
}
function Resolver-Otras {
    # Devuelve los nombres de las que quedaron desactivadas.
    $otras = @(Buscar-Otras)
    if (-not $otras.Count) { Write-Host "`nNo encontré otras tareas que actualicen o cambien ajustes." -ForegroundColor Green; return }
    Write-Host "`nOTRAS TAREAS PROGRAMADAS" -ForegroundColor Cyan
    Write-Host "Encontré $($otras.Count). Si dos tareas actualizan lo mismo, pueden estorbarse."
    Write-Host 'Si no sabe qué es una, o la puso su empresa, déjela.'
    foreach ($o in $otras) {
        $n = "$($o.Tarea.TaskPath)$($o.Tarea.TaskName)"
        Write-Host "`n  $n" -ForegroundColor Yellow
        Write-Host "    Parece que $($o.Hace)."
        Write-Host "    Ejecuta: $($o.Comando.Substring(0, [Math]::Min(200, $o.Comando.Length)))"
        $que = (Read-Host '    D = desactivar (se puede volver a activar), E = eliminar, ENTER = dejarla').Trim()
        $id = @{ TaskName = $o.Tarea.TaskName; TaskPath = $o.Tarea.TaskPath }
        try {
            if ($que -match '^[dD]') { $null = Disable-ScheduledTask @id; Write-Host '    Desactivada.' -ForegroundColor Green; $n }
            elseif ($que -match '^[eE]') {
                # Sin copia no se elimina.
                $dir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Tareas eliminadas'
                $null = New-Item -ItemType Directory -Path $dir -Force
                $xml = Join-Path $dir ((($n.Trim('\') -replace '[\\/:*?"<>|]', '_')) + '.xml')
                Export-ScheduledTask @id | Set-Content -LiteralPath $xml -Encoding Unicode
                if (-not (Test-Path -LiteralPath $xml) -or (Get-Item -LiteralPath $xml).Length -lt 50) { throw 'no se pudo guardar la copia' }
                Unregister-ScheduledTask @id -Confirm:$false
                Write-Host "    Eliminada. Copia: $xml" -ForegroundColor Green
            } else { Write-Host '    Se queda como está.' }
        } catch { Write-Host "    No se cambió: $($_.Exception.Message)" -ForegroundColor Red }
    }
}

try {
    $op = Join-Path $Destino 'opciones.json'
    $apagadas = @(); if (Test-Path -LiteralPath $op) { try { $apagadas = @((Get-Content -LiteralPath $op -Raw -Encoding UTF8 | ConvertFrom-Json).Desactivadas | Where-Object { $_ }) } catch { } }
    if ($Quitar) {
        Quitar-Tareas
        if (Test-Path -LiteralPath $Menu) { Remove-Item -LiteralPath $Menu -Recurse -Force }
        if (Test-Path -LiteralPath $Destino) { Remove-Item -LiteralPath $Destino -Recurse -Force }
        $nota = $(if ($apagadas.Count) { "`nEstas tareas siguen desactivadas. Si las quiere de vuelta, actívelas en el Programador de tareas:`n  " + ($apagadas -join "`n  ") })
        Salir "Listo. La PC ya no se actualiza sola con este programa.$nota" 'Green' 0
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

    $apagadas = @(@($apagadas) + @(Resolver-Otras) | Where-Object { $_ } | Select-Object -Unique)

    Quitar-Tareas
    $null = New-Item -ItemType Directory -Path $Destino -Force
    # Copia todo, también los .bat: así se puede borrar la carpeta de Descargas.
    $bat = [ordered]@{ 'ACTUALIZAR MI PC.bat' = 'Actualizar ahora'; 'SOLO REVISAR.bat' = 'Solo revisar'; 'REVISAR DRIVERS.bat' = 'Revisar drivers'; 'ACTIVAR CADA SEMANA.bat' = 'Cambiar día u hora'; 'QUITAR CADA SEMANA.bat' = 'Quitar' }
    if ($PSScriptRoot -ne $Destino) {
        foreach ($f in @('Actualizar-PC.ps1', 'Soporte-Windows.ps1', 'Revisar-Drivers.ps1', 'Avisos-y-Juegos.ps1', 'Programar-Actualizaciones.ps1') + @($bat.Keys)) {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $Destino -Force
        }
    }
    try {
        $null = New-Item -ItemType Directory -Path $Menu -Force
        $wsh = New-Object -ComObject WScript.Shell
        foreach ($f in $bat.Keys) { $l = $wsh.CreateShortcut((Join-Path $Menu "$($bat[$f]).lnk")); $l.TargetPath = Join-Path $Destino $f; $l.Save() }
    } catch { Write-Host "No se pudieron crear los accesos del menú Inicio: $($_.Exception.Message)" -ForegroundColor Yellow }
    @{ Juegos = $juegos; MinimoGB = 50; Desactivadas = $apagadas } | ConvertTo-Json | Set-Content -LiteralPath $op -Encoding UTF8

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
    Salir "Listo: cada $dia a las $([int]$h):00, $texto. Si la PC está apagada, lo hace al volver a entrar.`nYa puede borrar lo que descargó: todo quedó en $Destino`nÁbralo desde Inicio > Actualizar equipos.`nRegistros: $(Join-Path $Destino 'registros')" 'Green' 0
} catch {
    Salir "No se pudo completar: $($_.Exception.Message)" 'Red' 1
}
