#!/bin/bash
# =====================================================================
#  actualizar-mac.sh - Mantiene un Mac actualizado y con protecciones básicas.
#  Solo usa herramientas incluidas en macOS. Compatible con bash 3.2.
#
#  Uso (en Terminal):
#     bash actualizar-mac.sh               -> actualizar ahora
#     bash actualizar-mac.sh --instalar    -> actualización automática mensual
#     bash actualizar-mac.sh --desinstalar -> quitarla
#     (--desatendido lo usa la tarea automática; no lo ejecute a mano)
# =====================================================================

# ===================== CONFIGURACIÓN =====================
ETIQUETA="com.familia.actualizarmac"
CARPETA="/Library/Application Support/ActualizarMac"
CARPETA_LOG="/Library/Logs/ActualizarMac"
PLIST="/Library/LaunchDaemons/${ETIQUETA}.plist"
DIA_SEMANA=3      # 3 = miércoles: corre desde el segundo miércoles de cada mes
HORA_MINIMA=10    # no empezar antes de esta hora (24 h)
CONTACTO="la persona que le ayuda con la computadora"
# =========================================================

MODO="manual"
case "$1" in
  --instalar)    MODO="instalar" ;;
  --desinstalar) MODO="desinstalar" ;;
  --desatendido) MODO="desatendido" ;;
esac

if [ "$(id -u)" -ne 0 ]; then
  echo "Se necesita la contraseña de su Mac (al escribirla no se ven las letras; es normal)."
  exec sudo /bin/bash "$0" "$@"
fi

SCRIPT_ORIGEN="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
USUARIO="$(stat -f%Su /dev/console)"            # usuario con sesión abierta
[ "$USUARIO" = "root" ] && USUARIO=""
UID_USUARIO=""; [ -n "$USUARIO" ] && UID_USUARIO="$(id -u "$USUARIO")"

pausa() { [ "$MODO" != "desatendido" ] && read -r -p "$1" _ ; }

dialogo() {   # muestra una ventana al usuario, sin detener el script
  [ -z "$USUARIO" ] && return
  local texto="${1//\\/\\\\}"; texto="${texto//\"/\\\"}"
  launchctl asuser "$UID_USUARIO" sudo -u "$USUARIO" /usr/bin/osascript \
    -e "display dialog \"$texto\" with title \"Actualizar Mac\" buttons {\"OK\"} default button 1 giving up after 86400" \
    >/dev/null 2>&1 &
}

# ===================== DESINSTALAR =====================
if [ "$MODO" = "desinstalar" ]; then
  launchctl bootout "system/${ETIQUETA}" 2>/dev/null
  rm -f "$PLIST"
  rm -rf "$CARPETA"
  echo "Actualización automática eliminada. (Los registros quedan en $CARPETA_LOG)"
  pausa "Presione ENTER para cerrar"
  exit 0
fi

# ===================== INSTALAR =====================
if [ "$MODO" = "instalar" ]; then
  echo "Instalando la actualización automática mensual..."
  mkdir -p "$CARPETA" "$CARPETA_LOG"
  cp "$SCRIPT_ORIGEN" "$CARPETA/actualizar-mac.sh"
  # Solo root puede modificar el script: corre como root, y si otro usuario pudiera
  # editarlo, podría usarlo para obtener privilegios.
  chown -R root:wheel "$CARPETA"
  chmod 755 "$CARPETA" "$CARPETA/actualizar-mac.sh"
  xattr -d com.apple.quarantine "$CARPETA/actualizar-mac.sh" 2>/dev/null

  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>${ETIQUETA}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>${CARPETA}/actualizar-mac.sh</string>
    <string>--desatendido</string>
  </array>
  <!-- Revisa cada hora si ya toca; solo actualiza una vez al mes -->
  <key>StartInterval</key><integer>3600</integer>
  <key>RunAtLoad</key><false/>
  <key>StandardOutPath</key><string>${CARPETA_LOG}/launchd.log</string>
  <key>StandardErrorPath</key><string>${CARPETA_LOG}/launchd.log</string>
</dict>
</plist>
EOF
  chown root:wheel "$PLIST"; chmod 644 "$PLIST"
  launchctl bootout "system/${ETIQUETA}" 2>/dev/null
  if launchctl bootstrap system "$PLIST"; then
    echo "[OK] Instalado. Se actualizará solo desde el segundo miércoles de cada mes."
    echo "     Registros en: $CARPETA_LOG"
  else
    echo "[ERROR] No se pudo activar la tarea automática."
    pausa "Presione ENTER para cerrar"; exit 1
  fi
  read -r -p "¿Actualizar AHORA por primera vez? (s/n) " r
  if [[ "$r" =~ ^[sS] ]]; then MODO="manual"; else exit 0; fi
fi

# ===================== ¿TOCA ACTUALIZAR? (modo automático) =====================
MES="$(date +%Y-%m)"
MARCA="$CARPETA/ultimo-mes.txt"
if [ "$MODO" = "desatendido" ]; then
  A="$(date +%Y)"; M="$(date +%m)"; HOY=$((10#$(date +%d))); HORA=$((10#$(date +%H)))
  DOW1="$(date -j -f "%Y-%m-%d" "$A-$M-01" +%u)"                 # 1 = lunes ... 7 = domingo
  SEGUNDO=$(( 8 + ( (DIA_SEMANA - DOW1 + 7) % 7 ) ))
  [ "$HOY" -lt "$SEGUNDO" ] && exit 0
  [ "$HORA" -lt "$HORA_MINIMA" ] && exit 0
  [ -f "$MARCA" ] && [ "$(cat "$MARCA")" = "$MES" ] && exit 0      # ya se hizo este mes
  curl -sI --max-time 15 https://swscan.apple.com >/dev/null 2>&1 || exit 0   # sin internet: reintenta en 1 h
fi

# ===================== ACTUALIZACIÓN =====================
mkdir -p "$CARPETA_LOG"
LOG="$CARPETA_LOG/Actualizacion_$(date +%Y-%m-%d_%H-%M).txt"
exec > >(tee -a "$LOG") 2>&1

RESUMEN=""
VERDE=$'\033[32m'; AMARILLO=$'\033[33m'; ROJO=$'\033[31m'; CIAN=$'\033[36m'; NORMAL=$'\033[0m'
paso()  { echo ""; echo "${CIAN}=== $1 ===${NORMAL}"; }
ok()    { echo "  ${VERDE}[OK]${NORMAL} $1";    RESUMEN="${RESUMEN}[OK]     $1"$'\n'; }
aviso() { echo "  ${AMARILLO}[AVISO]${NORMAL} $1"; RESUMEN="${RESUMEN}[AVISO]  $1"$'\n'; }
error() { echo "  ${ROJO}[ERROR]${NORMAL} $1";  RESUMEN="${RESUMEN}[ERROR]  $1"$'\n'; }

echo "=========================================================="
echo "   ACTUALIZANDO SU MAC - NO LO APAGUE"
echo "   Puede tardar entre 5 y 30 minutos."
echo "=========================================================="
caffeinate -dimsu -w $$ &    # evita que se duerma mientras corre

paso "1/6 Versión de macOS"
VERSION="$(sw_vers -productVersion)"; MAYOR="${VERSION%%.*}"
echo "  macOS $VERSION ($(uname -m))"
# Revisado en diciembre de 2026. Actualice estos números cuando Apple saque otra versión.
if   [ "$MAYOR" -ge 26 ]; then ok "macOS $VERSION recibe actualizaciones de seguridad."
elif [ "$MAYOR" -eq 15 ]; then aviso "macOS 15 está en su último año de parches. Planee pasar a una versión más nueva."
else aviso "macOS $VERSION ya no recibe parches de seguridad. Pase a una versión más nueva si su Mac lo permite."
fi

paso "2/6 Actualizaciones automáticas de macOS y App Store"
SU="/Library/Preferences/com.apple.SoftwareUpdate"
defaults write "$SU" AutomaticCheckEnabled -bool true
defaults write "$SU" AutomaticDownload -bool true
defaults write "$SU" CriticalUpdateInstall -bool true
defaults write "$SU" ConfigDataInstall -bool true
defaults write "$SU" AutomaticallyInstallMacOSUpdates -bool true
defaults write /Library/Preferences/com.apple.commerce AutoUpdate -bool true
if [ "$(defaults read "$SU" CriticalUpdateInstall 2>/dev/null)" = "1" ] && \
   [ "$(defaults read "$SU" AutomaticallyInstallMacOSUpdates 2>/dev/null)" = "1" ]; then
  ok "Actualizaciones automáticas activadas."
else
  aviso "No se pudo confirmar la configuración de actualizaciones automáticas."
fi

paso "3/6 Actualizaciones de Apple (puede tardar)"
LISTA="$(softwareupdate -l 2>&1)"
NECESITA_REINICIO=0; NOMBRE=""; HUBO=0
while IFS= read -r linea; do
  case "$linea" in
    *"* Label: "*) NOMBRE="${linea#*Label: }" ;;
    *"Title: "*)
      [ -z "$NOMBRE" ] && continue
      HUBO=1
      if echo "$linea" | grep -q "Action: restart"; then
        NECESITA_REINICIO=1; aviso "Requiere reinicio: $NOMBRE"
      elif softwareupdate -i "$NOMBRE" >/dev/null 2>&1; then ok "Instalada: $NOMBRE"
      else error "Falló: $NOMBRE"; fi
      NOMBRE="" ;;
  esac
done <<< "$LISTA"
[ "$HUBO" -eq 0 ] && ok "No hay actualizaciones de Apple pendientes."

# Las que piden reinicio se dejan a "Actualización de software", para que el usuario las autorice.
if [ "$NECESITA_REINICIO" -eq 1 ] && [ "$MODO" = "manual" ] && [ -n "$USUARIO" ]; then
  launchctl asuser "$UID_USUARIO" sudo -u "$USUARIO" open "x-apple.systempreferences:com.apple.Software-Update-Settings.extension" 2>/dev/null
fi

if command -v xprotect >/dev/null 2>&1; then
  if xprotect update >/dev/null 2>&1; then ok "XProtect actualizado."
  else aviso "XProtect no se pudo actualizar ahora. macOS lo reintenta solo."; fi
fi

paso "4/6 Protecciones"
FW="/usr/libexec/ApplicationFirewall/socketfilterfw"
"$FW" --setglobalstate on >/dev/null 2>&1
"$FW" --setstealthmode on >/dev/null 2>&1
if "$FW" --getglobalstate 2>/dev/null | grep -qiE "enabled|state = 1"; then ok "Firewall activado."
else aviso "No se pudo confirmar que el firewall esté activado."; fi
if spctl --status 2>/dev/null | grep -q "enabled"; then ok "Gatekeeper activado."
else aviso "Gatekeeper está apagado. Actívelo en Configuración del Sistema > Privacidad y seguridad."; fi
if csrutil status 2>/dev/null | grep -q "enabled"; then ok "Protección de integridad del sistema (SIP) activada."
else aviso "SIP está desactivada y eso debilita la seguridad. Pida ayuda a $CONTACTO."; fi
if fdesetup status 2>/dev/null | grep -q "On"; then ok "FileVault (cifrado del disco) activado."
else aviso "FileVault está apagado: si roban el Mac, pueden leer sus archivos."; fi

paso "5/6 Microsoft Office"
MSU="/Library/Application Support/Microsoft/MAU2.0/Microsoft AutoUpdate.app/Contents/MacOS/msupdate"
if [ -x "$MSU" ] && [ -n "$USUARIO" ]; then
  if launchctl asuser "$UID_USUARIO" sudo -u "$USUARIO" "$MSU" --install >/dev/null 2>&1; then ok "Office actualizado."
  else aviso "Office no se pudo actualizar. Cierre Word y Excel y vuelva a intentar."; fi
else
  echo "  No está instalado o no hay sesión abierta. Se omite."
fi

paso "6/6 Homebrew (si existe)"
BREW=""
[ -x /opt/homebrew/bin/brew ] && BREW=/opt/homebrew/bin/brew
[ -z "$BREW" ] && [ -x /usr/local/bin/brew ] && BREW=/usr/local/bin/brew
if [ -n "$BREW" ]; then
  DUENO="$(stat -f%Su "$BREW")"
  if sudo -u "$DUENO" -H "$BREW" update >/dev/null 2>&1 && sudo -u "$DUENO" -H "$BREW" upgrade; then ok "Homebrew actualizado."
  else aviso "Homebrew no se pudo actualizar por completo."; fi
else
  echo "  No está instalado. Se omite."
fi

echo ""
echo "==================== RESUMEN ===================="
printf "%s" "$RESUMEN"
echo ""
echo "Registro: $LOG"
[ -d "$CARPETA" ] && echo "$MES" > "$MARCA"

if [ "$MODO" = "desatendido" ]; then
  PROBLEMAS="$(printf "%s" "$RESUMEN" | grep -v '^\[OK\]' | grep -v 'Requiere reinicio')"
  [ "$NECESITA_REINICIO" -eq 1 ] && dialogo "Hay una actualización de macOS lista. Guarde su trabajo y vaya a Configuración del Sistema > General > Actualización de software."
  [ -n "$PROBLEMAS" ] && dialogo "La actualización automática encontró algo que revisar. Tome una foto de este mensaje y envíela a $CONTACTO:

$PROBLEMAS"
elif [ "$NECESITA_REINICIO" -eq 1 ]; then
  echo "${AMARILLO}FALTA UN PASO: en 'Actualización de software', haga clic en 'Actualizar ahora'.${NORMAL}"
  pausa "Presione ENTER para cerrar"
else
  echo "${VERDE}Terminó. Lea los avisos del resumen, si hay.${NORMAL}"
  pausa "Presione ENTER para cerrar"
fi
exit 0
