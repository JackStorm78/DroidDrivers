# Detección USB sin abrir sesiones su repetidamente mientras se espera el OTG.
unset LD_PRELOAD LD_LIBRARY_PATH
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
[ "$(id -u)" = 0 ] && [ "$(getprop ro.product.device)" = miro ] || exit 1
stop=/data/data/com.termux/files/home/.antena-miro/fin.$1
trap 'exit 130' INT TERM HUP
while [ ! -f "$stop" ]; do
    for node in /sys/bus/usb/devices/*:*; do
        [ -r "$node/modalias" ] || continue
        parent=${node%:*}
        [ -r "$parent/idVendor" ] || continue
        [ "$(cat "$parent/idVendor")" != 1d6b ] || continue
        driver=$(readlink "$node/driver" 2>/dev/null)
        [ "${driver##*/}" != hub ] || continue
        exit 0
    done
    sleep 2
done
exit 0
