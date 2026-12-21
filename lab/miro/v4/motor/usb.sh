#!/system/bin/sh
# Diagnóstico local. Solo datos de identificación USB e interfaz, sin números de serie.
unset LD_PRELOAD LD_LIBRARY_PATH
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
[ "$(id -u)" = 0 ] || exit 1
[ "$(getprop ro.product.device)" = miro ] || { echo "El equipo no es miro." >&2; exit 1; }
for dir in /sys/bus/usb/devices/*:*; do
    [ -r "$dir/modalias" ] || continue
    base=${dir%:*}
    [ -r "$base/idVendor" ] && [ -r "$base/idProduct" ] || continue
    vid=$(cat "$base/idVendor"); pid=$(cat "$base/idProduct")
    [ "$vid" != 1d6b ] || continue
    alias=$(cat "$dir/modalias")
    driver=$(readlink "$dir/driver" 2>/dev/null)
    driver=${driver##*/}
    [ "$driver" != hub ] || continue
    auth=$(cat "$base/authorized" 2>/dev/null)
    net=-
    for device in "$dir"/net/*; do
        [ -d "$device/phy80211" ] || continue
        nm=${device##*/}
        case "$nm" in wlan[0-9]*|wlx*|wlp*|eth[0-9]*) ;; *) continue;; esac
        [ "$(readlink -f "/sys/class/net/$nm/device")" = "$(readlink -f "$dir")" ] || continue
        if [ "$net" != - ]; then net=MULTI; break; fi
        net=$nm
    done
    carrier=0
    if [ "$net" != - ] && [ "$net" != MULTI ]; then
        carrier=$(cat "/sys/class/net/$net/carrier" 2>/dev/null) || carrier=0
    fi
    printf '%s %s:%s %s %s %s %s %s\n' "${dir##*/}" "$vid" "$pid" "$alias" "${driver:--}" "$net" "${carrier:-0}" "${auth:-0}"
done
exit 0
