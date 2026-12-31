#Requires -Version 5.1
<#
    Avisos-y-Juegos.ps1
    Lo abre la tarea semanal al terminar, SIN permisos de administrador.
    1. Si se pidió, abre las tiendas de juegos para que actualicen. No las cierra ni cambia sus ajustes.
    2. Avisa si hay que reiniciar o si algo falló.
#>
$ErrorActionPreference = 'Stop'
$op     = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'opciones.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$estado = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'estado.json')   -Raw -Encoding UTF8 | ConvertFrom-Json
$mensajes = [System.Collections.Generic.List[string]]::new()

function Leer-Registro([string]$Ruta, [string]$Valor) {
    try { return (Get-ItemProperty -Path $Ruta -ErrorAction Stop).$Valor } catch { return $null }
}
function Primero-Que-Exista([string[]]$Rutas) {
    foreach ($r in $Rutas) { if ($r -and (Test-Path -LiteralPath $r)) { return $r } }
}
function Discos-Steam([string]$Exe) {
    # Steam puede tener juegos en varios discos.
    $carpeta = Split-Path $Exe
    $carpeta
    $lista = Join-Path $carpeta 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $lista) {
        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $lista -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) { $m.Groups[1].Value.Replace('\\', '\') }
    }
}
function Discos-Epic([string]$Exe) {
    $Exe
    foreach ($f in @(Get-ChildItem -Path "$env:ProgramData\Epic\EpicGamesLauncher\Data\Manifests\*.item" -ErrorAction SilentlyContinue)) {
        try { (Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json).InstallLocation } catch { }
    }
}
function Sin-Espacio([string[]]$Rutas) {
    # Letras de los discos con menos espacio que el mínimo.
    $letras = $Rutas | Where-Object { $_ -match '^[A-Za-z]:' } | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() } | Sort-Object -Unique
    foreach ($l in $letras) {
        $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='${l}:'"
        if ($d -and $d.FreeSpace -lt $op.MinimoGB * 1GB) { "${l}:" }
    }
}
function Abrir-Tienda([string]$Nombre, [string]$Proceso, [string]$Exe, [string[]]$Argumentos, [string[]]$Rutas) {
    if (-not $Exe) { return }                                                          # no está instalada
    if (Get-Process -Name $Proceso -ErrorAction SilentlyContinue) { return }           # ya está abierta y actualiza por su cuenta
    $llenos = @(Sin-Espacio $Rutas)
    if ($llenos.Count) { $mensajes.Add("No abrí ${Nombre}: quedan menos de $($op.MinimoGB) GB en $($llenos -join ', ')."); return }
    Start-Process -FilePath $Exe -ArgumentList $Argumentos
}

if ($op.Juegos) {
    $x86 = ${env:ProgramFiles(x86)}
    try {
        $steam = Primero-Que-Exista (Leer-Registro 'HKCU:\Software\Valve\Steam' 'SteamExe')
        if ($steam) { $steam = $steam.Replace('/', '\'); Abrir-Tienda 'Steam' 'steam' $steam '-silent' (Discos-Steam $steam) }
    } catch { $mensajes.Add("No se pudo abrir Steam: $($_.Exception.Message)") }
    try {
        $epic = Primero-Que-Exista "$x86\Epic Games\Launcher\Portal\Binaries\Win64\EpicGamesLauncher.exe", "$env:ProgramFiles\Epic Games\Launcher\Portal\Binaries\Win64\EpicGamesLauncher.exe", "$x86\Epic Games\Launcher\Portal\Binaries\Win32\EpicGamesLauncher.exe"
        if ($epic) { Abrir-Tienda 'Epic' 'EpicGamesLauncher' $epic '-silent' (Discos-Epic $epic) }
    } catch { $mensajes.Add("No se pudo abrir Epic: $($_.Exception.Message)") }
    try {
        $carpeta = Leer-Registro 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Battle.net' 'InstallLocation'
        $bnet = Primero-Que-Exista $(if ($carpeta) { "$carpeta\Battle.net.exe" }), "$x86\Battle.net\Battle.net.exe"
        if ($bnet) { Abrir-Tienda 'Battle.net' 'Battle.net' $bnet '--autostarted' $bnet }
    } catch { $mensajes.Add("No se pudo abrir Battle.net: $($_.Exception.Message)") }
}

if ($estado.Reiniciar) { $mensajes.Insert(0, 'Hay que reiniciar la PC para terminar de actualizar. Guarde su trabajo y reinicie cuando pueda.') }
if ($estado.SinSoporte) { $mensajes.Add('Su versión de Windows ya no tiene soporte normal. Abra SOLO REVISAR para ver cómo actualizarla. Si tiene Windows 10 con ESU, ignore este aviso.') }
if ($estado.Errores)   { $mensajes.Add("Algo no se pudo actualizar. Detalles: $($estado.Registro)") }
if ($mensajes.Count) {
    # 64 = información, 4096 = encima de las demás ventanas. Espera hasta que la persona lo vea.
    $null = (New-Object -ComObject WScript.Shell).Popup(($mensajes -join "`n`n"), 0, 'Actualizar equipo', 64 + 4096)
}
