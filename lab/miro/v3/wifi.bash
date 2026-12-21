#!/data/data/com.termux/files/usr/bin/bash
# Carga temporal para TP-Link 2357:0109. Sin red, sin servicios ni arranque.
set -eu -o pipefail
umask 077
die() { printf 'ALTO: %s\n' "$*" >&2; exit 1; }
(( EUID != 0 )) || die 'Abre una sesión normal de Termux, sin entrar a su.'
action=${1:-probar}
case "$action" in probar|estado|verificar) ;; *) die 'Opciones: probar | estado | verificar';; esac
command -v su >/dev/null || die 'No se encontró su.'
dir="$HOME/miro_usb_v3"
[[ $dir =~ ^/[A-Za-z0-9_./-]+$ && $HOME =~ ^/[A-Za-z0-9_./-]+$ ]] || die 'Extrae el paquete en una carpeta sin espacios bajo HOME.'
module=11c23b90e73d7d57782abf69c0c1d3305181b049a7c33d1369b322b23aa71b0a
firmware=b15bc955fba2fc3abc093affe62c9f7284a0b84d4f13f8ce55366488dc9aad8b
first=ea9edd20f92d85ac830b3b8ebf0c1a50c2f6f8454b009adfb059739c91658a71
last=4aff98f1e29f8c0880f18c495ec42b88c3347f377f832ad079cae504408b36ad
if [ "$action" != estado ]; then
    fw="$HOME/realtek-2357/rtl8192eu_nic.bin"
    printf '%s  %s\n' "$first" "$dir/inicio.bin" "$firmware" "$fw" "$last" "$dir/final.bin" | sha256sum -c - || die 'Revisa el ZIP y el firmware previo en ~/realtek-2357/.'
    sum=$(cat "$dir/inicio.bin" "$fw" "$dir/final.bin" | sha256sum) || die 'Fallo de lectura.'
    [ "${sum%% *}" = "$module" ] || die 'El módulo ensamblado no coincide.'
    echo 'Miro v3. Módulo con firmware local verificado.'
    [ "$action" != verificar ] || exit 0
    echo 'Guarda tu trabajo. Mantén conectado el TP-Link por OTG.'
    echo 'Módulo experimental sin firma del fabricante. Puede bloquear o reiniciar el teléfono.'
    echo 'Solo esta sesión. Sin cambios en SELinux, arranque ni ruta de firmware.'
    read -r -p 'Escribe PROBAR para continuar: ' answer
    [ "$answer" = PROBAR ] || die 'Cancelado sin cambios.'
fi
su -c "/system/bin/sh -s -- $action $dir $HOME $module" <<'ANDROID'
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
umask 077
[ "$(id -u)" = 0 ] || { echo "Falta root"; exit 1; }
act=$1
base=$2
usr=$3
ko_hash=$4
tmp=''
err() { echo "ALTO: $*" >&2; exit 1; }
hashok() {
    sum=$(sha256sum "$1") || return 1
    [ "${sum%% *}" = "$2" ]
}
cleanup() {
    case "$tmp" in
      /data/local/tmp/mirowifi.????????)
        rm -f "$tmp/rtl8xxxu.ko"
        rmdir "$tmp" || echo "Revisa el temporal $tmp" >&2 ;;
    esac
}
trap cleanup EXIT
trap 'exit 130' HUP INT TERM
is_v3() {
    [ "$(cat /sys/module/rtl8xxxu/version 2>/dev/null)" = 3.0 ] &&
    [ "$(cat /sys/module/rtl8xxxu/srcversion 2>/dev/null)" = 80997782DC245A96A3C4EC9 ]
}
events() {
    dmesg 2>/dev/null | grep -Ei 'rtl8xxxu|rtl8192eu|8192eu_nic|usb [0-9]+-[0-9.]+: (Firmware revision|Firmware checksum|Firmware failed|Fatal -|Invalid firmware|Failed to register|rtl8xxxu_[a-z_]+: |LLT table)' |
        grep -Eiv 'ssid|serial|([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}' |
        grep -v 'firmware: attempted ' | tail -n 24
}
before=''
logdriver() {
    now=$(events)
    [ -n "$now" ] || { echo "Sin mensajes del controlador disponibles."; return; }
    if [ -n "$before" ] && [ "$before" = "$now" ]; then
        echo "Sin mensajes nuevos de rtl8xxxu."
        return
    fi
    if [ -n "$before" ]; then
        last=$(printf '%s\n' "$before" | tail -n 1)
        case "$now" in
            *"$last"*) now=${now#*"$last"}; echo 'Mensajes del intento actual:' ;;
            *) echo 'Mensajes recientes del kernel, pueden incluir intentos anteriores:' ;;
        esac
    else
        echo 'Mensajes recientes, pueden incluir intentos anteriores:'
    fi
    printf '%s\n' "$now" | tail -n 12
}
find_usb() {
    for port in /sys/bus/usb/devices/*; do
        [ -r "$port/idVendor" ] && [ -r "$port/idProduct" ] || continue
        [ "$(cat "$port/idVendor"):$(cat "$port/idProduct")" = 2357:0109 ] || continue
        for iface in "$port":*; do
            [ -r "$iface/modalias" ] || continue
            case "$(cat "$iface/modalias")" in usb:v2357p0109d*icFFiscFFipFFin*) echo "$iface";; esac
        done
    done
}
usbnet() {
    for net in "$intf"/net/*; do
        [ -d "$net" ] && [ -d "$net/phy80211" ] && echo "${net##*/}"
    done
    return 0
}
state() {
    echo "Kernel $(uname -r)"
    if [ -d "$intf/ieee80211" ]; then echo "Radio Wi-Fi USB registrada"; fi
    if [ -d /sys/module/rtl8xxxu ]; then echo 'Módulo presente'; else echo 'Módulo ausente'; fi
    if is_v3; then echo "Miro v3 identificada"; fi
    if [ -L "$intf/driver" ]; then
        d=$(readlink "$intf/driver")
        echo "Controlador USB: ${d##*/}"
    else echo "USB sin controlador enlazado"; fi
    for net in $(usbnet); do
        echo "INTERFAZ USB: $net"
        echo "Estado de enlace: $(cat /sys/class/net/$net/operstate) | portadora: $(cat /sys/class/net/$net/carrier 2>/dev/null)"
        echo "RX $(cat /sys/class/net/$net/statistics/rx_bytes) bytes / TX $(cat /sys/class/net/$net/statistics/tx_bytes) bytes"
        if ip -4 addr show dev "$net" 2>/dev/null | grep -q 'inet '; then echo 'IPv4 asignada'; else echo 'Sin dirección IPv4'; fi
    done
}
[ "$(getprop ro.product.device)" = miro ] || err 'Este modelo no es miro.'
[ "$(uname -r)" = 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k ] || err 'Cambió el kernel. No cargues este archivo.'
[ "$(uname -m)" = aarch64 ] && [ "$(getconf PAGE_SIZE)" = 4096 ] || err 'Arquitectura o páginas distintas.'
set -- $(find_usb)
[ "$#" = 1 ] || { logdriver; err 'Se requiere exactamente un TP-Link 2357:0109 con OTG activo.'; }
intf=$1
port=${intf%:*}
echo "USB 2357:0109 en ${intf##*/}"
if [ "$act" = estado ]; then state; logdriver; exit 0; fi
[ "$(getprop ro.build.version.incremental)" = OS4.0.4.0.XOMCNXM ] || err 'La ROM cambió.'
[ "$(cat "$port/authorized")" = 1 ] || err 'Android no autorizó el adaptador.'
[ -d /sys/module/cfg80211 ] && [ -d /sys/module/mac80211 ] || err 'Faltan las dependencias activas de Xiaomi.'
hashok /vendor/lib/modules/cfg80211.ko 971fbc49fcb245bb2e191dfbf645cd3923190ebe19242fcc39d69dc559f395cc || err 'cfg80211 de otra versión.'
hashok /vendor/lib/modules/mac80211.ko b115b132ed0be2f780efa2e32b9f4907f638e81a2d1d2082449efdbbaa94e34c || err 'mac80211 de otra versión.'
echo 'Modelo, ROM, kernel y módulos Wi-Fi verificados.'
if [ -d /sys/module/rtl8xxxu ] && ! is_v3; then
    err 'Hay otra versión en memoria o no se pudo verificar. Desconecta el TP-Link, reinicia, reconecta y ejecuta solo la v3.'
fi
if [ -L "$intf/driver" ]; then
    d=$(readlink "$intf/driver")
    [ "${d##*/}" = rtl8xxxu ] || err 'Otro controlador ya está usando el adaptador.'
    echo 'El controlador ya está enlazado.'
else
    driver=/sys/bus/usb/drivers/rtl8xxxu
    mode=load
    if [ -d /sys/module/rtl8xxxu ]; then
        [ -d "$driver" ] || err 'rtl8xxxu está en memoria pero no se registró como controlador USB.'
        [ -e "$driver/bind" ] || err 'El kernel no expone la opción de enlace de rtl8xxxu.'
        mode=bind
        echo 'Módulo presente. Se reutiliza sin descargarlo.'
    else
        [ "$(cat /proc/sys/kernel/modules_disabled)" = 0 ] || err 'Android no permite cargar módulos en esta sesión.'
        command -v insmod >/dev/null || err 'insmod no está disponible.'
    fi
    if [ "$mode" = load ]; then
        tmp=$(mktemp -d /data/local/tmp/mirowifi.XXXXXXXX) || err 'No se pudo crear el directorio temporal.'
        cat "$base/inicio.bin" "$usr/realtek-2357/rtl8192eu_nic.bin" "$base/final.bin" >"$tmp/rtl8xxxu.ko" || err 'No se pudo ensamblar el controlador.'
        hashok "$tmp/rtl8xxxu.ko" "$ko_hash" || err 'No coincide la copia del módulo. No se cargó.'
    fi
    before=$(events)
    [ "$(find_usb)" = "$intf" ] && [ ! -L "$intf/driver" ] && [ "$(cat "$port/authorized")" = 1 ] || err 'Cambió el estado del USB.'
    if [ "$mode" = bind ]; then
        echo "Reintentando enlace de ${intf##*/} con rtl8xxxu..."
        printf '%s' "${intf##*/}" >"$driver/bind"
        rc=$?
    else
        echo 'Cargando rtl8xxxu v3...'
        insmod "$tmp/rtl8xxxu.ko"
        rc=$?
    fi
    if [ "$rc" != 0 ]; then
        logdriver
        [ "$mode" = bind ] && err "Falló el enlace USB ($rc). El módulo se conserva."
        err "insmod falló ($rc). No fuerces la carga."
    fi
    is_v3 || { state; logdriver; err "No pude confirmar la versión del controlador en memoria."; }
    i=0
    while [ "$i" -lt 5 ] && [ -z "$(usbnet)" ]; do sleep 1; i=$((i+1)); done
    [ "$(find_usb)" = "$intf" ] || { logdriver; err 'Se perdió la conexión USB.'; }
fi
[ "$(find_usb)" = "$intf" ] && is_v3 || err 'Cambió el adaptador o el módulo.'
set -- $(usbnet)
[ "$#" = 1 ] || { state; logdriver; err 'No apareció una interfaz inalámbrica USB única.'; }
name=$1
case "$name" in *[!A-Za-z0-9_.-]*|'') err 'Nombre de interfaz inesperado.';; esac
d=$(readlink "$intf/driver")
[ "${d##*/}" = rtl8xxxu ] && [ "$(readlink -f /sys/class/net/$name/device)" = "$(readlink -f "$intf")" ] || err 'No se confirmó la relación entre la red y el USB.'
if ! ip link set dev "$name" up; then state; logdriver; err 'Se creó la interfaz pero no se pudo activar.'; fi
state
if [ -n "$before" ]; then logdriver; fi
flags=$(cat "/sys/class/net/$name/flags") || err 'No se pudieron leer las banderas de la interfaz.'
[ "$((flags & 1))" = 1 ] || err 'La interfaz existe, pero no quedó activa.'
[ "$(readlink -f /sys/class/net/$name/device)" = "$(readlink -f "$intf")" ] || err 'Se perdió el adaptador.' 
echo "ACTIVADA: $name en el TP-Link. Falta comprobar asociación al router y tráfico."
ANDROID
