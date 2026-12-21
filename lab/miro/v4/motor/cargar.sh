# Texto fijo ejecutado con sh en Android. El plan de módulos entra por stdin.
set +x
unset LD_PRELOAD LD_LIBRARY_PATH
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
umask 077
base=$1
path=$2
key=$3
node=/sys/bus/usb/devices/$path
parent=${node%:*}
tmp=''
err() { echo "  ALTO · $*" >&2; exit 1; }
cleanup() {
    case "$tmp" in /data/local/tmp/antena4.????????) rm -rf "$tmp";; esac
}
trap cleanup EXIT
trap 'exit 130' HUP INT TERM
hashok() { sum=$(sha256sum "$1") && [ "${sum%% *}" = "$2" ]; }
sameusb() {
    [ -d "$node" ] && [ "$(cat "$parent/authorized" 2>/dev/null)" = 1 ] &&
    [ "$(cat "$parent/idVendor" 2>/dev/null):$(cat "$parent/idProduct" 2>/dev/null)" = "$key" ] &&
    [ "$(cat "$parent/devnum" 2>/dev/null)" = "$devnum" ] || return 1
    case "$(cat "$node/modalias")" in $pattern) return 0;; *) return 1;; esac
}
matches() {
    [ "$(cat /sys/module/$1/version 2>/dev/null)" = "$2" ] &&
    [ "$(cat /sys/module/$1/srcversion 2>/dev/null)" = "$3" ]
}
[ "$(id -u)" = 0 ] && [ "$(getprop ro.product.device)" = miro ] && [ "$(getprop ro.build.version.incremental)" = OS4.0.4.0.XOMCNXM ] || err "Modelo, root o ROM diferentes."
[ "$(uname -r)" = 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k ] && [ "$(uname -m)" = aarch64 ] && [ "$(getconf PAGE_SIZE)" = 4096 ] || err "Cambió el kernel."
[ -d /sys/module/cfg80211 ] && [ -d /sys/module/mac80211 ] || err "Faltan módulos Wi-Fi de Xiaomi."
hashok /vendor/lib/modules/cfg80211.ko 971fbc49fcb245bb2e191dfbf645cd3923190ebe19242fcc39d69dc559f395cc || err "Cambió cfg80211."
hashok /vendor/lib/modules/mac80211.ko b115b132ed0be2f780efa2e32b9f4907f638e81a2d1d2082449efdbbaa94e34c || err "Cambió mac80211."
read -r op driver pattern || err "Sin plan."
[ "$op" = driver ] && [ -n "$pattern" ] || err "Plan no válido."
devnum=$(cat "$parent/devnum") || err "USB ausente."
sameusb && [ ! -L "$node/driver" ] || err "Cambió el USB o ya está ocupado."
tmp=$(mktemp -d /data/local/tmp/antena4.XXXXXXXX) || err "Falta espacio temporal."
existing=0
[ ! -d "/sys/bus/usb/drivers/$driver" ] || existing=1
doneplan=0
while read -r op a b c hash; do
    sameusb || err "Cambió el USB durante la carga."
    case "$op" in
      base) [ -d "/sys/module/$a" ] || err "Falta la dependencia $a.";;
      ko)
        case "$a" in *[!a-z0-9_]*|'') err "Nombre de módulo inválido.";; esac
        if [ -d "/sys/module/$a" ]; then
            matches "$a" "$b" "$c" || err "Otra versión de $a está en memoria. No se reemplazará."
            continue
        fi
        [ ! -L "$node/driver" ] || err "Otro controlador se adelantó."
        [ "$(cat /proc/sys/kernel/modules_disabled)" = 0 ] || err "El sistema impide cargar módulos."
        file="$tmp/$a.ko"
        if [ "$a" = rtl8xxxu ]; then
            [ "$key" = 2357:0109 ] || err "La v3 solo vale para tu TP-Link."
            cat "$base/modulos/inicio.bin" "$base/firmware/rtlwifi/rtl8192eu_nic.bin" "$base/modulos/final.bin" >"$file" || err "No se logró montar la v3."
        else
            cat "$base/modulos/$a.ko" >"$file" || err "No se pudo preparar $a."
        fi
        hashok "$file" "$hash" || err "No coincide $a."
        echo "  Cargando $a"
        insmod "$file" </dev/null || err "El kernel rechazó $a. No se forzó la carga."
        matches "$a" "$b" "$c" || err "No se confirmó la versión de $a."
        rm -f "$file";;
      fw)
        case "$a" in fw[0-9][0-9]) ;; *) err "Destino no válido.";; esac
        dest=/sys/module/antena_fw/$a
        [ -f "$dest" ] || err "No está el receptor del firmware."
        [ "$(cat "$dest")" = 1 ] && continue
        cat "$base/firmware/$b" >"$tmp/periferico" || err "Falta $b."
        hashok "$tmp/periferico" "$hash" || err "No coincide el firmware $b."
        dd if="$tmp/periferico" of="$dest" bs=4096 2>"$tmp/ddlog" || { head -n 1 "$tmp/ddlog" >&2; err "El kernel no recibió $b."; }
        [ "$(cat "$dest")" = 1 ] || err "El firmware $b no se validó."
        rm -f "$tmp/periferico";;
      end) [ "$driver" = "$a" ] || err "Plan inconsistente."; doneplan=1;break;;
      *) err "Operación de carga inválida.";;
    esac
done
[ "$doneplan" = 1 ] || err "Plan incompleto."
if [ ! -L "$node/driver" ]; then
    [ "$existing" = 1 ] || err "El controlador se cargó pero no se enlazó al USB. Usa antena detectar."
    # Al cambiar de familia puede que el dispositivo se conectara antes de tener
    # su firmware en memoria. Solo reintentar si el controlador ya estaba cargado.
    [ -e "/sys/bus/usb/drivers/$driver/bind" ] && sameusb || err "Sin enlace del controlador."
    printf '%s' "$path" >"/sys/bus/usb/drivers/$driver/bind" || err "Falló el enlace USB."
fi
actual=$(readlink "$node/driver") || err "Sin enlace con la interfaz USB."
[ "${actual##*/}" = "$driver" ] || err "Otro controlador tomó la interfaz."
echo "  Controlador USB enlazado · $driver"
