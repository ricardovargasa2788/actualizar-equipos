#Requires -Version 5.1
<#
    Soporte-Windows.ps1
    Dice si una versión de Windows todavía recibe arreglos de seguridad y, si no, qué hacer.
    Lo usa Actualizar-PC.ps1. No cambia nada ni usa internet: compara con la lista de abajo.
    Fechas de Microsoft, revisadas el 2026-12-31:
      https://learn.microsoft.com/windows/release-health/windows11-release-information
      https://learn.microsoft.com/windows/release-health/release-information
#>
param([Parameter(Mandatory)][int]$Compilacion, [string]$Edicion = '', [datetime]$Hoy = (Get-Date).Date)

$Actual   = '26H2'
$Revisada = '2026-12-31'
# Hogar = Home y Pro. Empresa = Enterprise y Education. 'no' = ya terminó.
$Versiones = @{
    26300 = @{ V = '26H2'; Hogar = '2028-10-10'; Empresa = '2029-10-09' }
    28000 = @{ V = '26H1'; Hogar = '2028-03-14'; Empresa = '2029-03-13' }
    26200 = @{ V = '25H2'; Hogar = '2027-10-12'; Empresa = '2028-10-10' }
    26100 = @{ V = '24H2'; Hogar = 'no'; Empresa = '2027-10-12'; LTSC = '2029-10-09'; IoT = '2034-10-10' }
    22631 = @{ V = '23H2'; Hogar = 'no'; Empresa = 'no' }
    22621 = @{ V = '22H2'; Hogar = 'no'; Empresa = 'no' }
    22000 = @{ V = '21H2'; Hogar = 'no'; Empresa = 'no' }
    19045 = @{ V = '22H2'; Hogar = 'no'; Empresa = 'no' }
    19044 = @{ V = '21H2'; Hogar = 'no'; Empresa = 'no'; LTSC = '2027-01-12'; IoT = '2032-01-13' }
    17763 = @{ V = '1809'; Hogar = 'no'; Empresa = 'no'; LTSC = '2029-01-09'; IoT = '2029-01-09' }
}
$once    = $Compilacion -ge 22000
$empresa = $Edicion -match '^(Enterprise|Education|IoTEnterprise|ServerRdsh)'
$grupo   = $(if ($Edicion -match '^IoTEnterpriseS') { 'IoT' } elseif ($Edicion -match '^EnterpriseS') { 'LTSC' } elseif ($empresa) { 'Empresa' } else { 'Hogar' })
$fecha   = $null
if ($Versiones.ContainsKey($Compilacion)) {
    $x = $Versiones[$Compilacion]
    $fecha = $(if ($x[$grupo]) { $x[$grupo] } else { $x.Empresa })
} elseif ($Compilacion -lt 26100) { $fecha = 'no' }                 # todas las demás anteriores ya terminaron

$r = [pscustomobject]@{ Estado = ''; Texto = ''; Pasos = @(); Pagina = '' }
if (-not $fecha) {
    $r.Estado = 'desconocido'
    $r.Texto  = "Esta versión no está en la lista, que es del $Revisada. Puede ser más nueva o de prueba (Insider). Confirme en https://learn.microsoft.com/windows/release-health/"
    return $r
}
$dias = $(if ($fecha -eq 'no') { -1 } else { (([datetime]$fecha) - $Hoy).Days })
if ($dias -gt 180) { $r.Estado = 'bien'; $r.Texto = "Tiene soporte hasta el $fecha."; return $r }

if ($dias -ge 0) { $r.Estado = 'pronto'; $r.Texto = "El soporte termina el $fecha. Le quedan $dias día(s)." }
else             { $r.Estado = 'vencido'; $r.Texto = 'Esta versión ya no tiene soporte normal: Microsoft no le corrige fallas de seguridad gratis a todos.' }

if ($empresa) {
    $r.Pasos = @('Si la PC es de una empresa o centro de estudio, pregunte a quien la administra. No la actualice por su cuenta.',
        "Si es suya, abra Configuración > Windows Update > Buscar actualizaciones e instale Windows 11 $Actual si aparece.")
    return $r
}
$r.Pagina = 'https://www.microsoft.com/software-download/windows11'
$comunes = @('Copie a otro disco o a la nube lo que no puede perder.', 'Conecte el cargador y libere espacio: el Asistente de Microsoft pide al menos 9 GB libres.')
if ($once) {
    $r.Pasos = $comunes + @(
        'Abra Configuración > Windows Update > Buscar actualizaciones.',
        "Si aparece Windows 11, versión $Actual, elija Descargar e instalar. Es gratis y conserva sus archivos y programas.",
        "Si no aparece, use el Asistente de instalación de Microsoft: $($r.Pagina)",
        'Si dice que la PC no cumple los requisitos, no la fuerce: Microsoft no lo recomienda.',
        'Al terminar, ejecute este programa otra vez.')
} else {
    $r.Pasos = $comunes + @(
        'Revise si la PC acepta Windows 11 con la app Comprobación de estado del PC, de Microsoft: https://support.microsoft.com/windows/e0edbbfb-cfc5-4011-868b-2ce77ac7c70e',
        'Si la acepta: Configuración > Actualización y seguridad > Windows Update. Si no aparece Windows 11, use el Asistente de instalación: ' + $r.Pagina,
        'Si no la acepta: en esa misma pantalla busque Inscribirse en actualizaciones de seguridad extendidas (ESU). Pide una cuenta de Microsoft y protege hasta el 2027-10-12: https://www.microsoft.com/windows/extended-security-updates',
        'Para ESU necesita Windows 10 versión 22H2. Si tiene una anterior, instálela primero desde Windows Update.',
        'Si ya se inscribió en ESU, sigue recibiendo arreglos: no tiene que hacer nada hasta esa fecha.')
}
return $r
