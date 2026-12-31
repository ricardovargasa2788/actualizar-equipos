# Prueba la tarea semanal y las tiendas de juegos con un Windows imitado. No instala ni cambia nada.
# Uso: pwsh -File pruebas/Probar-Semanal.ps1
$ErrorActionPreference = 'Stop'
$win = Join-Path (Split-Path $PSScriptRoot) 'windows'
$tmp = Join-Path ([IO.Path]::GetTempPath()) "semanal-$PID"
$global:Fallas = 0
function Comprobar($que, $bien) { if ($bien) { "ok     $que" } else { $global:Fallas++; "FALLA  $que" } }

$env:ProgramFiles = Join-Path $tmp 'pf'; ${env:ProgramFiles(x86)} = 'C:\x86'; $env:ProgramData = Join-Path $tmp 'pd'
$env:SystemRoot = 'C:\Windows'; $env:CommonProgramFiles = Join-Path $tmp 'cpf'; $env:SystemDrive = 'C:'; $env:USERDOMAIN = 'PC'; $env:USERNAME = 'ana'
$global:W = $null
function Nuevo { $global:W = @{ Resp = [Collections.Queue]::new(); Tareas = @{}; Inicios = @(); Abiertos = @(); Popup = $null; Dueno = 'ana'; Libre = 500GB; Corriendo = @(); Hay = @(); Vdf = ''; Wmi = 0; Reinicio = $false; Llamo = @(); Otras = @(); Cambio = @(); SinCopia = $false; Accesos = @() } }

# --- Windows imitado ---
function Read-Host($t) { if ($W.Resp.Count) { $W.Resp.Dequeue() } else { '' } }
function Get-ScheduledTask($TaskName) { if ($TaskName) { $W.Tareas[$TaskName] } else { $W.Otras } }
function Disable-ScheduledTask($TaskName, $TaskPath) { $W.Cambio += "D $TaskName" }
function Export-ScheduledTask($TaskName, $TaskPath) { if ($W.SinCopia) { throw 'sin acceso' }; '<Task>' + ('x' * 100) + '</Task>' }
function Unregister-ScheduledTask($TaskName, $TaskPath, [switch]$Confirm) { if ($TaskPath) { $W.Cambio += "E $TaskName" } else { $W.Tareas.Remove($TaskName) } }
function New-ScheduledTaskAction($Execute, $Argument) { @{ Exe = $Execute; Arg = $Argument } }
function New-ScheduledTaskTrigger([switch]$Weekly, $DaysOfWeek, $At) { @{ Dia = $DaysOfWeek; Hora = $At } }
function New-ScheduledTaskSettingsSet([switch]$StartWhenAvailable, [switch]$DontStopIfGoingOnBatteries, [switch]$AllowStartIfOnBatteries, [switch]$RunOnlyIfNetworkAvailable, $MultipleInstances, $ExecutionTimeLimit) { @{ Tarde = [bool]$StartWhenAvailable } }
function New-ScheduledTaskPrincipal($UserId, $LogonType, $RunLevel) { @{ Usuario = $UserId; Nivel = $RunLevel } }
function Register-ScheduledTask($TaskName, $Action, $Trigger, $Settings, $Principal, $Description) { $W.Tareas[$TaskName] = @{ A = $Action; T = $Trigger; S = $Settings; P = $Principal } }
function Start-ScheduledTask($TaskName) { if (-not $W.Tareas[$TaskName]) { throw "no existe $TaskName" }; $W.Inicios += $TaskName }
function Get-CimInstance {
    param([Parameter(Position = 0)]$ClassName, $Filter, $Namespace)
    switch ($ClassName) {
        'Win32_Process'     { @{ X = 1 } }
        'Win32_LogicalDisk' { [pscustomobject]@{ FreeSpace = $(if ($W.Libre -is [hashtable]) { $W.Libre[$Filter.Substring(10, 1)] } else { $W.Libre }) } }
        default             { if ($W.Wmi -lt 0) { throw 'Clase no válida' }; @{ Store = 1 } }
    }
}
function Invoke-CimMethod { param([Parameter(ValueFromPipeline)]$InputObject, $MethodName) process { if ($MethodName -eq 'GetOwner') { [pscustomobject]@{ Domain = 'PC'; User = $W.Dueno } } else { $W.Llamo += $MethodName; [pscustomobject]@{ ReturnValue = $W.Wmi } } } }
function Get-Process { param($Id, $Name) if ($Id) { return [pscustomobject]@{ SessionId = 1 } }; if ($W.Corriendo -contains $Name) { 1 } }
function Start-Process { param($FilePath, $ArgumentList) $W.Abiertos += "$FilePath $ArgumentList" }
function Get-ItemProperty { param($Path) if ($Path -like '*Valve*' -and $W.Hay -contains 'steam') { return [pscustomobject]@{ SteamExe = 'c:/steam/steam.exe' } }; throw 'no hay' }
function Test-Path { param([Parameter(Position = 0)]$Path, $LiteralPath)
    $p = "$Path$LiteralPath"
    if ($p -like '*steam.exe') { return $W.Hay -contains 'steam' }; if ($p -like '*libraryfolders.vdf') { return [bool]$W.Vdf }
    if ($p -like '*Epic*Win64*') { return $W.Hay -contains 'epic' }; if ($p -like '*Battle.net.exe') { return $W.Hay -contains 'bnet' }
    if ($p -like 'HKLM:*') { return $W.Reinicio }
    Microsoft.PowerShell.Management\Test-Path -LiteralPath $p }
function Get-Content { param($LiteralPath, [switch]$Raw, $Encoding) if ($LiteralPath -like '*.vdf') { return $W.Vdf }; Microsoft.PowerShell.Management\Get-Content -LiteralPath $LiteralPath -Raw }
function Split-Path { param([Parameter(Position = 0)]$Path) if ($Path -match '^[a-z]:\\') { return $Path.Substring(0, $Path.LastIndexOf('\')) }; Microsoft.PowerShell.Management\Split-Path $Path }
function Join-Path { param([Parameter(Position = 0)]$Path, [Parameter(Position = 1)]$ChildPath) if (-not $Path) { $Path = "$tmp/escritorio" }; if ($Path -match '^[a-z]:') { return "$Path\$ChildPath" }; Microsoft.PowerShell.Management\Join-Path $Path $ChildPath }
function New-Object { param($ComObject, [Parameter(Position = 0)]$T, [Parameter(Position = 1)]$A)
    if ($T -eq 'byte[]') { return , ([byte[]]::new([int]$A[0])) }
    $o = [pscustomobject]@{ Tipo = $ComObject }
    if ($ComObject -eq 'WScript.Shell') { $o | Add-Member ScriptMethod Popup { param($t) $W.Popup = $t } ; $o | Add-Member ScriptMethod CreateShortcut { param($r) $W.Accesos += $r; $x = [pscustomobject]@{ TargetPath = '' }; $x | Add-Member ScriptMethod Save { }; $x }; return $o }
    throw 'Windows Update imitado' }

$prog = Join-Path $win 'Programar-Actualizaciones.ps1'; $pc = 'Actualizar equipo cada semana'; $av = 'Actualizar equipo - avisos y juegos'
$dest = Join-Path $env:ProgramFiles 'ActualizarEquipos'
try {
    # --- Activar ---
    Nuevo; & $prog 6>$null; $t = $W.Tareas[$pc]
    Comprobar 'ENTER a todo: domingo a las 10, sin juegos' ($t.T.Dia -eq 'Sunday' -and $t.T.Hora.Hour -eq 10 -and -not (Get-Content (Join-Path $dest 'opciones.json') | ConvertFrom-Json).Juegos)
    Comprobar 'La que actualiza va como administrador; la de tiendas, no' ($t.P.Nivel -eq 'Highest' -and $W.Tareas[$av].P.Nivel -eq 'Limited')
    Comprobar 'Corre la copia protegida, en modo automático' ($t.A.Arg -like "*$dest*Actualizar-PC.ps1*-Automatico" -and $t.S.Tarde)
    $faltan = @(Get-ChildItem $win -File | Where-Object { -not (Test-Path (Join-Path $dest $_.Name)) }).Name
    Comprobar "Copia todos los archivos ($($faltan -join ', '))" (-not $faltan)
    Comprobar 'Deja 5 accesos en el menú Inicio' ($W.Accesos.Count -eq 5)
    Nuevo; & (Join-Path $dest 'Programar-Actualizaciones.ps1') 6>$null
    Comprobar 'Se puede repetir desde la copia, sin Descargas' ($W.Tareas[$pc] -and (Test-Path (Join-Path $dest 'Actualizar-PC.ps1')))
    Comprobar 'No arranca sin pedirlo' (-not $W.Inicios)
    Nuevo; 'lunas', 'Miércoles', '30', '22', 's', 's' | ForEach-Object { $W.Resp.Enqueue($_) }; & $prog 6>$null
    Comprobar 'Repite si el día o la hora no valen; acepta tildes' ($W.Tareas[$pc].T.Dia -eq 'Wednesday' -and $W.Tareas[$pc].T.Hora.Hour -eq 22)
    Comprobar 'Con juegos y primera vez ahora' ((Get-Content (Join-Path $dest 'opciones.json') | ConvertFrom-Json).Juegos -and $W.Inicios -contains $pc)
    Nuevo; $W.Dueno = 'otro'; & $prog 6>$null
    Comprobar 'Se detiene si la sesión es de otra cuenta' ($LASTEXITCODE -eq 1 -and -not $W.Tareas.Count)

    # --- Otras tareas ---
    function Otra($n, $exe, $arg, $ruta = '\', $estado = 'Ready') { [pscustomobject]@{ TaskName = $n; TaskPath = $ruta; State = $estado; Actions = @([pscustomobject]@{ Execute = $exe; Arguments = $arg }) } }
    $null = New-Item -ItemType Directory $tmp -Force
    'choco upgrade all -y' | Set-Content "$tmp/semanal.ps1"; 'Copy-Item a b' | Set-Content "$tmp/respaldo.ps1"
    $lote = @((Otra 'Mi winget' 'cmd.exe' '/c winget upgrade --all'), (Otra 'Choco' 'powershell.exe' "-File `"$tmp/semanal.ps1`""), (Otra 'Defender' 'powershell.exe' '-Command Set-MpPreference -PUAProtection 1'),
        (Otra 'Respaldo' 'powershell.exe' "-File $tmp/respaldo.ps1"), (Otra 'GoogleUpdate' 'C:\g\updater.exe' '--wake'), (Otra 'DelSistema' 'UsoClient.exe' 'StartScan' '\Microsoft\Windows\UpdateOrchestrator\'), (Otra 'YaInactiva' 'winget.exe' 'upgrade --all' '\' 'Disabled'))
    Nuevo; $W.Otras = $lote; $s = & $prog *>&1 | Out-String -Width 300
    Comprobar 'Encuentra 3: por comando, por script y de ajustes' ($s -like '*Encontré 3.*' -and $s -like '*\Mi winget*' -and $s -like '*\Choco*' -and $s -like '*cambia ajustes de Windows*')
    Comprobar 'Ignora respaldo, Google, Windows y desactivadas' ($s -notlike '*Respaldo*' -and $s -notlike '*GoogleUpdate*' -and $s -notlike '*DelSistema*' -and $s -notlike '*YaInactiva*')
    Comprobar 'Con ENTER no toca ninguna y activa la nueva' (-not $W.Cambio -and $W.Tareas[$pc])
    Nuevo; $W.Otras = $lote; '', '', '', 'd', 'e', '' | ForEach-Object { $W.Resp.Enqueue($_) }; $s = & $prog *>&1 | Out-String -Width 300
    Comprobar 'Desactiva una, elimina otra y deja la tercera' (($W.Cambio -join ',') -eq 'D Mi winget,E Choco')
    Comprobar 'Guarda copia de la eliminada' ((Get-ChildItem $tmp -Recurse -Filter 'Choco.xml').Length -gt 50)
    $W.Otras = @(); $W.Resp.Clear(); & $prog 6>$null; $s = & $prog -Quitar *>&1 | Out-String -Width 300
    Comprobar 'Al quitar recuerda la desactivada, aun tras repetir' ($s -like '*siguen desactivadas*\Mi winget*')
    Nuevo; $W.Otras = @($lote[0]); $W.SinCopia = $true; '', '', '', 'e' | ForEach-Object { $W.Resp.Enqueue($_) }; $s = & $prog *>&1 | Out-String -Width 300
    Comprobar 'Si no puede guardar copia, no elimina' (-not $W.Cambio -and $s -like '*No se cambió*')

    Nuevo; '', '', 's' | ForEach-Object { $W.Resp.Enqueue($_) }; & $prog 6>$null   # deja los juegos activados para lo que sigue

    # --- Corrida semanal ---
    $src = [IO.File]::ReadAllText((Join-Path $dest 'Actualizar-PC.ps1'))
    $src = [regex]::Replace($src, '(?s)\$esAdmin = .*?\.IsInRole\(.*?\)\r?\n', "`$esAdmin = `$true`r`n")
    [IO.File]::WriteAllText((Join-Path $dest 'Actualizar-PC.ps1'), $src)
    function Read-Host($t) { $W.Llamo += 'PREGUNTO'; '' }; function Restart-Computer { $W.Llamo += 'REINICIO' }
    function Start-Transcript { param($Path, [switch]$Force) Set-Content -LiteralPath $Path x }; function Stop-Transcript { }
    Nuevo; $W.Tareas[$av] = 1; $W.Reinicio = $true; $W.Wmi = 0
    1..15 | ForEach-Object { $null = New-Item -Force -ItemType File (Join-Path $dest ("registros/Actualizacion_2020-01-{0:00}_10-00.txt" -f $_)) }
    & (Join-Path $dest 'Actualizar-PC.ps1') -Automatico *>$null
    $e = Get-Content (Join-Path $dest 'estado.json') | ConvertFrom-Json
    Comprobar 'No pregunta ni reinicia; deja el aviso' ($W.Llamo -notcontains 'PREGUNTO' -and $W.Llamo -notcontains 'REINICIO' -and $e.Reiniciar -and $W.Inicios -contains $av)
    Comprobar 'Cuenta los errores' ($e.Errores -ge 1)
    Comprobar 'Pide la búsqueda a Microsoft Store' ($W.Llamo -contains 'UpdateScanMethod')
    Comprobar 'Guarda solo 12 registros' (@(Get-ChildItem (Join-Path $dest 'registros')).Count -eq 12)
    foreach ($x in @{ N = 'poco espacio'; L = 10GB; R = 0 }, @{ N = 'Windows sin esa función'; L = 500GB; R = -1 }) {
        Nuevo; $W.Tareas[$av] = 1; $W.Libre = $x.L; $W.Wmi = $x.R; & (Join-Path $dest 'Actualizar-PC.ps1') -Automatico *>$null
        Comprobar "Microsoft Store, $($x.N): sigue sin fallar" ($W.Llamo -notcontains 'UpdateScanMethod' -and $W.Inicios -contains $av)
    }

    # --- Tiendas y avisos ---
    $j = Join-Path $dest 'Avisos-y-Juegos.ps1'
    function Estado($r, $e) { @{ Reiniciar = $r; Errores = $e; Registro = 'x' } | ConvertTo-Json | Set-Content (Join-Path $dest 'estado.json') }
    Estado $false 0; Nuevo; $W.Hay = 'steam', 'epic', 'bnet'; & $j
    Comprobar 'Abre las tres tiendas, sin aviso' ($W.Abiertos.Count -eq 3 -and -not $W.Popup)
    Nuevo; $W.Hay = 'steam', 'epic'; $W.Corriendo = , 'steam'; & $j
    Comprobar 'No toca la que ya está abierta' ($W.Abiertos.Count -eq 1 -and $W.Abiertos[0] -like '*Epic*')
    Nuevo; $W.Hay = , 'steam'; $W.Vdf = '"path"  "D:\\Juegos"'; $W.Libre = @{ C = 500GB; D = 5GB }; & $j
    Comprobar 'Con un disco de juegos lleno no abre Steam y avisa' (-not $W.Abiertos -and $W.Popup -like '*Steam*D:*')
    Nuevo; & $j; Comprobar 'Sin tiendas no hace nada' (-not $W.Abiertos -and -not $W.Popup)
    Estado $true 1; Nuevo; & $j; Comprobar 'Avisa del reinicio y del error' ($W.Popup -like 'Hay que reiniciar*Algo no se pudo*')

    # --- Quitar ---
    Nuevo; $W.Tareas[$pc] = 1; $W.Tareas[$av] = 1; & $prog -Quitar 6>$null
    Comprobar 'Quitar borra las tareas y la carpeta' (-not $W.Tareas.Count -and -not (Test-Path $dest))
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
"`nFallas: $global:Fallas"; exit $global:Fallas
