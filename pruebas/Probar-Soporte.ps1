# Prueba las fechas de soporte de Windows. Uso: pwsh -File pruebas/Probar-Soporte.ps1
$s = Join-Path (Split-Path $PSScriptRoot) 'windows/Soporte-Windows.ps1'
$fallas = 0
foreach ($c in @(
    @(26300, 'Professional', '2026-12-31', 'bien', '2028-10-10'), @(26300, 'Core', '2026-12-31', 'bien', '2028-10-10'), @(26300, 'Enterprise', '2026-12-31', 'bien', '2029-10-09'),
    @(28000, 'Core', '2026-12-31', 'bien', '2028-03-14'), @(26200, 'ProfessionalEducation', '2026-12-31', 'bien', '2027-10-12'), @(26200, 'Education', '2026-12-31', 'bien', '2028-10-10'),
    @(26200, 'Core', '2027-04-14', 'bien', ''), @(26200, 'Core', '2027-04-15', 'pronto', '180 día'), @(26200, 'Core', '2027-10-12', 'pronto', ' 0 día'), @(26200, 'Core', '2027-10-13', 'vencido', ''),
    @(26100, 'Core', '2026-12-31', 'vencido', ''), @(26100, 'Enterprise', '2026-12-31', 'bien', '2027-10-12'), @(26100, 'EnterpriseS', '2026-12-31', 'bien', '2029-10-09'), @(26100, 'IoTEnterpriseS', '2026-12-31', 'bien', '2034-10-10'),
    @(22631, 'Professional', '2026-12-31', 'vencido', ''), @(22631, 'Enterprise', '2026-12-31', 'vencido', ''), @(22000, 'Core', '2026-12-31', 'vencido', ''),
    @(19045, 'Core', '2026-12-31', 'vencido', ''), @(19041, 'Core', '2026-12-31', 'vencido', ''), @(19044, 'EnterpriseS', '2026-12-31', 'pronto', '2027-01-12'), @(19044, 'IoTEnterpriseS', '2026-12-31', 'bien', '2032-01-13'), @(17763, 'EnterpriseS', '2026-12-31', 'bien', '2029-01-09'),
    @(30000, 'Core', '2026-12-31', 'desconocido', 'Insider'), @(26120, 'Core', '2026-12-31', 'desconocido', 'Insider'))) {
    $r = & $s -Compilacion $c[0] -Edicion $c[1] -Hoy $c[2]
    $pasos = @($r.Pasos).Count; $bien = $r.Estado -eq $c[3] -and $r.Texto -like "*$($c[4])*" -and (($pasos -gt 0) -eq ($c[3] -in 'pronto', 'vencido'))
    if (-not $bien) { $fallas++ }
    "$(if ($bien) { 'ok    ' } else { 'FALLA ' }) $($c[0]) $($c[1]) al $($c[2]): $($r.Estado), $pasos pasos"
}
$diez = (& $s -Compilacion 19045 -Edicion Core -Hoy '2026-12-31').Pasos -join ' '; $once = (& $s -Compilacion 22631 -Edicion Core -Hoy '2026-12-31').Pasos -join ' '; $emp = & $s -Compilacion 22631 -Edicion Enterprise -Hoy '2026-12-31'
foreach ($p in @(('Windows 10 menciona ESU', ($diez -like '*ESU*2027-10-12*')), ('Windows 11 no menciona ESU', ($once -notlike '*ESU*' -and $once -like '*26H2*')), ('Empresa: no manda a instalar por su cuenta', ($emp.Pasos[0] -like '*pregunte*' -and -not $emp.Pagina)))) { if (-not $p[1]) { $fallas++ }; "$(if ($p[1]) { 'ok    ' } else { 'FALLA ' }) $($p[0])" }
"`nFallas: $fallas"; exit $fallas
