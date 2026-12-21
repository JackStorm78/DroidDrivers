set +x
op=$1
path=$2
key=$3
drv=$4
orig=$5
band=$6
token=$7
hidden=${8:-0}
stop=/data/data/com.termux/files/home/.antena-miro/fin.$token
unset LD_PRELOAD LD_LIBRARY_PATH
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
umask 077
err() { echo "ALTO: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || err "Falta root."
if [ "$op" = connect ]; then
IFS= read -r nethex && IFS= read -r keyhex || exit 1
case "$nethex$keyhex" in *[!a-f0-9]*) err "Datos no válidos.";; esac
[ ${#nethex} -ge 2 ] && [ ${#nethex} -le 64 ] && [ "$((${#nethex} % 2))" = 0 ] && [ ${#keyhex} = 64 ] || err "Formato incorrecto."
fi
[ "$(getprop ro.product.device)" = miro ] || err "Otro equipo."
sys=/sys/class/net
n=$orig
iface=/sys/bus/usb/devices/$path
parent=${iface%:*}
usb=$(readlink -f "$iface") || err "No se encontró la interfaz USB."
idx=$(cat "$sys/$orig/ifindex") || err "Se desconectó el USB."
devnum=$(cat "$parent/devnum") || err "No hay dispositivo."
same() {
    [ -n "$idx" ] && [ -d "$sys/$1/phy80211" ] &&
    [ "$(cat "$sys/$1/ifindex" 2>/dev/null)" = "$idx" ] &&
    [ "$(readlink -f "$sys/$1/device" 2>/dev/null)" = "$usb" ] &&
    [ -d "/sys/bus/usb/drivers/$drv" ] &&
    [ "$(readlink -f "$usb/driver" 2>/dev/null)" = "$(readlink -f "/sys/bus/usb/drivers/$drv")" ] &&
    [ "$(cat "$parent/authorized" 2>/dev/null)" = 1 ] &&
    [ "$(cat "$parent/devnum" 2>/dev/null)" = "$devnum" ] &&
    [ "$(cat "$parent/idVendor" 2>/dev/null):$(cat "$parent/idProduct" 2>/dev/null)" = "$key" ]
}
same "$orig" || err "Cambió la interfaz inalámbrica USB."
status() {
    net=$orig
    echo "  Interfaz    $net"
    if [ "$(cat "$sys/$net/carrier" 2>/dev/null)" = 1 ]; then echo '  Enlace      conectado'; else echo '  Enlace      sin asociación'; fi
    if ip -4 addr show dev "$net" 2>/dev/null | grep -q 'inet .*scope global'; then echo '  IPv4        asignada'; else echo '  IPv4        sin confirmar'; fi
    report=$(dumpsys connectivity 2>/dev/null | grep -E '^[[:space:]]*(Active default network:|NetworkAgentInfo\{)')
    def=$(printf '%s\n' "$report" | sed -n 's/^[[:space:]]*Active default network: *\([0-9][0-9]*\) *$/\1/p' | head -n 1)
    line=$(printf '%s\n' "$report" | grep -F "InterfaceName: $net " | head -n 1)
    idnet=$(printf '%s\n' "$line" | sed -n 's/^.*NetworkAgentInfo{network{\([0-9][0-9]*\)}.*/\1/p')
    if printf '%s\n' "$line" | grep -qw VALIDATED; then echo '  Internet    validado por Android'; else echo '  Internet    sin validar'; fi
    if [ -z "$def" ] || [ -z "$idnet" ]; then echo '  Principal   sin confirmar'
    elif [ "$idnet" = "$def" ]; then echo '  Principal   sí, el USB es la red predeterminada'
    else echo '  Principal   Android usa otra red por defecto'; fi
    echo "  RX / TX     $(cat "$sys/$net/statistics/rx_bytes") / $(cat "$sys/$net/statistics/tx_bytes") bytes"
}
if [ "$op" = estado ]; then status; exit 0; fi
[ "$op" = connect ] || [ "$op" = menu ] || err "Acción no válida."
[ "$(uname -r)" = 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k ] && [ "$(getprop ro.build.version.incremental)" = OS4.0.4.0.XOMCNXM ] || err "Cambió la ROM o el kernel."
case "$orig" in wlan0|eth*) err "Interfaz reservada o en uso.";; esac
if [ "$key" = 2357:0109 ] && [ "$drv" = rtl8xxxu ]; then
    [ "$(cat /sys/module/rtl8xxxu/version 2>/dev/null)" = 3.0 ] && [ "$(cat /sys/module/rtl8xxxu/srcversion 2>/dev/null)" = 80997782DC245A96A3C4EC9 ] || err "Hay otra versión del módulo. Reinicia antes de volver a probar."
fi
bin=/data/data/com.termux/files/usr/bin
wpa=$bin/wpa_supplicant
cli=$bin/wpa_cli
"$wpa" -v 2>&1 | grep -q 'wpa_supplicant v' || err "No se pudo iniciar wpa_supplicant de Termux."
v4() { ip -4 addr show dev "$n" 2>/dev/null | grep -q 'inet .*scope global'; }
same "$orig" || err "El USB cambió."
[ ! -e "$sys/eth7" ] || err "eth7 está ocupada. No se modificó."
same "$orig" || err "El USB cambió."
if [ ! -r "$sys/$orig/carrier" ] || ! cat "$sys/$orig/carrier" >/dev/null 2>&1; then
    ip link set dev "$orig" up || err "No se pudo activar el USB."
fi
[ "$(cat "$sys/$orig/carrier" 2>/dev/null)" = 0 ] || err "El USB no está listo o ya tiene enlace. Usa antena estado."
if v4; then err "$orig ya tiene IP. Se conserva."; fi
tmp=$(mktemp -d /data/local/tmp/mirosta.XXXXXXXX) || err "No hay espacio temporal."
pid=''
changed=0
cleanup() {
    trap '' INT HUP TERM
    if [ -n "$pid" ]; then
        if [ -S "$tmp/ctrl/$n" ]; then
            "$cli" -p "$tmp/ctrl" -i "$n" terminate >/dev/null 2>&1 || :
        fi
        if [ "$(readlink "/proc/$pid/exe" 2>/dev/null)" = "$(readlink -f "$wpa")" ] && [ -n "$tmp" ]; then
            kill -TERM "$pid" 2>/dev/null || :
        fi
    fi
    if [ "$op" = menu ] && same "$orig"; then
        sleep 1
        same "$orig" && ip link set dev "$orig" up || :
    fi
    if [ "$changed" = 1 ]; then
        sleep 1
        if same eth7 && [ ! -e "$sys/$orig" ]; then
            ip link set dev eth7 down && same eth7 && ip link set dev eth7 name "$orig" || echo "Para restaurar el nombre vuelve a conectar el USB."
        fi
        if same "$orig"; then
            ip link set dev "$orig" up && echo "USB restaurado a $orig." || echo "Reconecta el USB."
        elif same eth7; then
            echo "Quedó eth7. Desconecta y reconecta el USB."
        fi
    fi
    case "$tmp" in /data/local/tmp/mirosta.????????) rm -rf "$tmp";; esac
}
trap cleanup EXIT
trap 'exit 130' HUP INT TERM
if [ "$op" = menu ]; then
    printf 'ctrl_interface=%s/ctrl\nupdate_config=0\np2p_disabled=1\n' "$tmp" > "$tmp/menu.conf" || err "No se pudo iniciar el menú."
    "$wpa" -i "$n" -D nl80211 -c "$tmp/menu.conf" </dev/null >"$tmp/eventos" 2>&1 &
    pid=$!
    ask() { "$cli" -p "$tmp/ctrl" -i "$n" "$1" 2>/dev/null; }
    i=0
    while [ ! -S "$tmp/ctrl/$n" ] && [ "$i" -lt 6 ]; do
        kill -0 "$pid" 2>/dev/null || err "No se pudo iniciar el cliente Wi-Fi."
        sleep 1; i=$((i+1))
    done
    [ "$(ask ping)" = PONG ] || err "No responde el cliente Wi-Fi."
    case "$(ask scan)" in OK|FAIL-BUSY) ;; *) err "El adaptador no pudo buscar redes. Reconecta el USB.";; esac
    i=0
    while [ "$i" -lt 20 ]; do
        sleep 1; i=$((i+1))
        same "$orig" || err "USB desconectado."
        rows=$(ask scan_results) || err "Sin respuesta del cliente Wi-Fi."
        if [ "$i" -ge 2 ] && ! ask status | grep -q "^wpa_state=SCANNING" && printf '%s\n' "$rows" | grep -q '^[[:xdigit:]][[:xdigit:]]:'; then break; fi
    done
    printf '%s\n' "$rows" | cut -f2-
    exit 0
fi
{
    printf 'ctrl_interface=%s/ctrl\nupdate_config=0\np2p_disabled=1\n' "$tmp"
    printf 'network={\n ssid=%s\n proto=RSN\n key_mgmt=WPA-PSK\n ieee80211w=1\n psk=%s\n' "$nethex" "$keyhex"
    if [ "$hidden" = 1 ]; then echo " scan_ssid=1"; fi
    case "$band" in
        0) ;;
        2) echo ' freq_list=2412 2417 2422 2427 2432 2437 2442 2447 2452 2457 2462 2467 2472 2484';;
        5) echo ' freq_list=5160 5170 5180 5190 5200 5210 5220 5230 5240 5260 5280 5300 5320 5500 5520 5540 5560 5580 5600 5620 5640 5660 5680 5700 5720 5745 5765 5785 5805 5825 5845 5865 5885';;
        *) err "Banda incorrecta.";;
    esac
    echo '}' 
} > "$tmp/net.conf" || err "No se pudo crear la configuración privada."
unset keyhex nethex
same "$orig" || err "Cambió el USB."
changed=1
ip link set dev "$orig" down || err "No se pudo bajar $orig."
same "$orig" || err "Se perdió el USB."
if ip link set dev "$orig" name eth7; then
    n=eth7
    echo "USB verificado. Nombre temporal eth7."
else
    echo "HyperOS rechazó el cambio de nombre. Se probará la asociación en $orig."
fi
same "$n" || err "El USB cambió al iniciar."
ip link set dev "$n" up || err "No se pudo activar $n."
sleep 1
same "$n" || err "Se perdió el USB."
"$wpa" -i "$n" -D nl80211 -c "$tmp/net.conf" < /dev/null >"$tmp/eventos" 2>&1 &
pid=$!
echo "Conectando al router mediante $n..."
reason() {
    f=$tmp/eventos
    if grep -Eqi 'WRONG_KEY|pre-shared key may be incorrect' "$f"; then echo "El router rechazó la autenticación. Comprueba la clave y el modo WPA2."
    elif grep -Eqi 'not permitted|permission denied' "$f"; then echo "Android denegó un permiso al cliente Wi-Fi."
    elif grep -Eqi 'failed to read|failed to parse|unknown global field' "$f"; then echo "El cliente rechazó la configuración."
    elif grep -Eqi 'failed to initialize driver|driver initialization failed|could not configure driver|failed to init' "$f"; then echo "No se pudo iniciar nl80211 en el adaptador."
    elif grep -q 'CTRL-EVENT-ASSOC-REJECT' "$f"; then echo "El router rechazó la asociación."
    elif grep -q 'CTRL-EVENT-SCAN-FAILED' "$f"; then echo "Falló la búsqueda del router."
    elif grep -q 'CTRL-EVENT-NETWORK-NOT-FOUND' "$f"; then echo "No se encontró una red compatible. Verifica el nombre exacto, la banda y WPA2-Personal."
    else echo "Último estado WPA: ${state:-sin respuesta}."; fi
}
state=''
ok=0
i=0
while [ "$i" -lt 50 ]; do
    i=$((i+1))
    sleep 1
    [ ! -f "$stop" ] || exit 0
    same "$n" || exit 42
    kill -0 "$pid" 2>/dev/null || { reason; if grep -Eq "WRONG_KEY|pre-shared key may be incorrect" "$tmp/eventos"; then exit 43; fi; err "El cliente Wi-Fi terminó."; }
    if [ -S "$tmp/ctrl/$n" ]; then
        rm -f "$tmp/net.conf"
        st=$("$cli" -p "$tmp/ctrl" -i "$n" status 2>/dev/null | sed -n 's/^wpa_state=\([A-Z0-9_]*\)$/\1/p' | head -n 1)
        if [ -n "$st" ] && [ "$st" != "$state" ]; then state=$st; echo "WPA: $state"; fi
    fi
    if grep -Eq 'WRONG_KEY|pre-shared key may be incorrect' "$tmp/eventos"; then reason; exit 43; fi
    if [ "$(cat "$sys/$n/carrier" 2>/dev/null)" = 1 ] && { [ "$state" = COMPLETED ] || grep -q 'CTRL-EVENT-CONNECTED' "$tmp/eventos"; }; then
        ok=1; break
    fi
done
[ "$ok" = 1 ] || { reason; exit 43; }
rm -f "$tmp/net.conf" "$tmp/eventos"
freq=$("$cli" -p "$tmp/ctrl" -i "$n" status 2>/dev/null | sed -n 's/^freq=\([0-9][0-9]*\)$/\1/p' | head -n 1)
case "$freq" in
    24??) actual=2; human='2.4 GHz';;
    5???) actual=5; human='5 GHz';;
    *) actual=0; human='';;
esac
if [ "$band" != 0 ] && [ "$actual" != 0 ] && [ "$actual" != "$band" ]; then
    err "El enlace no usa la banda elegida. Se detuvo la sesión."
fi
echo "ASOCIADO: enlace WPA2"
[ -z "$human" ] || echo "Banda       $human  ·  $freq MHz"
i=0
while [ "$i" -lt 30 ]; do
    [ ! -f "$stop" ] || exit 0
    same "$n" || exit 42
    kill -0 "$pid" 2>/dev/null || err "Terminó el cliente Wi-Fi."
    v4 && break
    sleep 1
    i=$((i+1))
done
[ "$(cat "$sys/$n/carrier" 2>/dev/null)" = 1 ] || err "Se perdió la asociación."
if dumpsys ethernet 2>/dev/null | grep -qw "$n"; then echo "Android menciona $n en Ethernet."; else echo "No se confirmó que Ethernet gestione $n."; fi
if v4; then
    echo "IPv4 asignada a $n."
    if ip -4 route show table all dev "$n" 2>/dev/null | grep -q '^default '; then echo "Hay ruta predeterminada para $n en una tabla de Android."; fi
    i=0
    while [ "$i" -lt 5 ]; do
        [ ! -f "$stop" ] || exit 0
        same "$n" || exit 42
        if dumpsys connectivity 2>/dev/null | grep -F "InterfaceName: $n " | grep -qw VALIDATED; then
            echo "INTERNET: Android validó la red de $n."; break
        fi
        i=$((i+1))
        sleep 2
    done
    if [ "$i" = 5 ]; then echo "Internet aún sin confirmar por Android."; fi
else
    echo "SIN IPv4. La asociación funcionó, falta la configuración de red de Android."
fi
echo "RX $(cat "$sys/$n/statistics/rx_bytes") bytes / TX $(cat "$sys/$n/statistics/tx_bytes") bytes."
echo "Puedes minimizar Termux. Ctrl+C para terminar."
while same "$n" && kill -0 "$pid" 2>/dev/null; do [ ! -f "$stop" ] || exit 0; sleep 2; done
sleep 1
if ! same "$n"; then exit 42; fi
echo "Terminó la sesión del USB."
