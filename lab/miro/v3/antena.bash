#!/data/data/com.termux/files/usr/bin/bash
# Antena · miro / TP-Link 2357:0109 · Termux · no usar desde su.
set +x
set +a
set -euo pipefail
umask 077
unset config creds keyhex
fail() { printf '  %s\n' "$*" >&2; exit 1; }
(( EUID != 0 )) || fail 'Abre una sesión normal de Termux.'
action=${1:-iniciar}
folder=$HOME/.antena-miro
profile=$folder/preferida
case "$action" in
  olvidar) rm -f -- "$profile"; echo 'Red preferida eliminada. La conexión activa se conserva.'; exit 0;;
  iniciar|menu|estado) ;;
  *) echo 'Uso: antena  |  antena menu  |  antena estado  |  antena olvidar'; exit 2;;
esac
command -v su >/dev/null || fail 'No se encontró su.'
command -v python >/dev/null || fail 'Falta Python de Termux.'
[[ -d $folder && ! -L $folder ]] || mkdir -m 700 "$folder" || fail 'Revisa ~/.antena-miro'
chmod 700 "$folder"
accent='' reset='' dim=''
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then accent=$'\033[1;36m'; reset=$'\033[0m'; dim=$'\033[2m'; fi
title() { printf '\n  %s%s%s\n' "$accent" "$*" "$reset"; }
title 'ANTENA    /    Wi-Fi USB'
printf '  %sTP-Link    ·    2.4 GHz    ·    WPA2%s\n\n' "$dim" "$reset"
common=$(cat <<'ANDROID'
set +x
unset LD_PRELOAD LD_LIBRARY_PATH
PATH=/system/bin:/system/xbin:/vendor/bin
export PATH
umask 077
err() { echo "ALTO: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || err "Falta root."
[ "$(getprop ro.product.device)" = miro ] && [ "$(uname -r)" = 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k ] || err "Cambió el equipo o kernel."
sys=/sys/class/net
isusb() {
    p=$(readlink -f "$sys/$1/device" 2>/dev/null) || return 1
    [ -d "$sys/$1/phy80211" ] && [ -d /sys/bus/usb/drivers/rtl8xxxu ] &&
    [ "$(readlink -f "$p/driver")" = "$(readlink -f /sys/bus/usb/drivers/rtl8xxxu)" ] &&
    [ "$(cat "${p%/*}/idVendor" 2>/dev/null):$(cat "${p%/*}/idProduct" 2>/dev/null)" = 2357:0109 ]
}
present() {
    for device in /sys/bus/usb/devices/*; do
        [ -f "$device/idVendor" ] || continue
        [ "$(cat "$device/idVendor")" = 2357 ] && [ "$(cat "$device/idProduct")" = 0109 ] && return 0
    done
    return 1
}
status() {
    if isusb eth7; then net=eth7
    elif isusb wlan1; then net=wlan1
    else echo '  TP-Link sin interfaz activa.'; return; fi
    echo "  Interfaz    $net"
    if [ "$(cat "$sys/$net/carrier" 2>/dev/null)" = 1 ]; then echo '  Enlace      conectado'; else echo '  Enlace      sin asociación'; fi
    if ip -4 addr show dev "$net" 2>/dev/null | grep -q 'inet .*scope global'; then echo '  IPv4        asignada'; fi
    report=$(dumpsys connectivity 2>/dev/null | grep -E '^[[:space:]]*(Active default network:|NetworkAgentInfo\{)')
    def=$(printf '%s\n' "$report" | sed -n 's/^[[:space:]]*Active default network: *\([0-9][0-9]*\) *$/\1/p' | head -n 1)
    line=$(printf '%s\n' "$report" | grep -F "InterfaceName: $net " | head -n 1)
    idnet=$(printf '%s\n' "$line" | sed -n 's/^.*NetworkAgentInfo{network{\([0-9][0-9]*\)}.*/\1/p')
    if printf '%s\n' "$line" | grep -qw VALIDATED; then echo '  Internet    validado por Android'; fi
    if [ -z "$def" ] || [ -z "$idnet" ]; then echo '  Principal   sin confirmar'
    elif [ "$idnet" = "$def" ]; then echo '  Principal   sí, el TP-Link es la red predeterminada'
    else echo '  Principal   Android usa otra red por defecto'; fi
    echo "  RX / TX     $(cat "$sys/$net/statistics/rx_bytes") / $(cat "$sys/$net/statistics/tx_bytes") bytes"
}
ANDROID
)
if [[ $action == estado ]]; then su -c "$common
status"; exit; fi
[[ -t 0 && -t 2 ]] || fail 'Ejecuta antena desde una ventana de Termux.'
if command -v flock >/dev/null; then
  exec 9>"$folder/sesion"
  flock -n 9 || fail 'Antena ya está abierta. Usa antena estado o termina la sesión con Ctrl+C.'
fi
trap 'exit 130' INT TERM HUP
prepare=$(cat <<'ANDROID'
if isusb eth7 || { isusb wlan1 && [ "$(cat "$sys/wlan1/carrier" 2>/dev/null)" = 1 ]; }; then
    status >&2
    echo BUSY
    exit 0
fi
if ! present; then
    echo '  Esperando el TP-Link por OTG…   Ctrl+C para salir.' >&2
    while ! present; do sleep 2; done
fi
if [ -d /sys/module/rtl8xxxu ]; then
    i=0
    while [ "$i" -lt 6 ] && ! isusb wlan1; do sleep 1; i=$((i+1)); done
fi
if isusb wlan1; then echo READY
elif isusb eth7; then echo BUSY
else echo LOAD; fi
ANDROID
)
radio=$(cat <<'RADIO'
set +x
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
[ "$(getprop ro.product.device)" = miro ] && [ "$(uname -r)" = 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k ] || err "Cambió el equipo o kernel."
[ "$(cat /sys/module/rtl8xxxu/version 2>/dev/null)" = 3.0 ] && [ "$(cat /sys/module/rtl8xxxu/srcversion 2>/dev/null)" = 80997782DC245A96A3C4EC9 ] || err "Primero activa el módulo v3."
bin=/data/data/com.termux/files/usr/bin
wpa=$bin/wpa_supplicant
cli=$bin/wpa_cli
"$wpa" -v 2>&1 | grep -q 'wpa_supplicant v' || err "No se pudo iniciar wpa_supplicant de Termux con root. Verifica su instalación."
orig=wlan1
n=$orig
sys=/sys/class/net
usb=$(readlink -f "$sys/$orig/device") || err "No se encontró wlan1."
idx=$(cat "$sys/$orig/ifindex") || err "No se encontró wlan1."
same() {
    [ -n "$idx" ] && [ -d "$sys/$1/phy80211" ] &&
    [ "$(cat "$sys/$1/ifindex" 2>/dev/null)" = "$idx" ] &&
    [ "$(readlink -f "$sys/$1/device")" = "$usb" ] &&
    [ "$(readlink -f "$usb/driver")" = "$(readlink -f /sys/bus/usb/drivers/rtl8xxxu)" ] &&
    [ -d /sys/bus/usb/drivers/rtl8xxxu ] &&
    [ "$(cat "${usb%/*}/idVendor" 2>/dev/null):$(cat "${usb%/*}/idProduct" 2>/dev/null)" = 2357:0109 ]
}
v4() { ip -4 addr show dev "$n" 2>/dev/null | grep -q 'inet .*scope global'; }
same "$orig" || err "wlan1 no corresponde al TP-Link v3. No se modificó."
[ ! -e "$sys/eth7" ] || err "eth7 está ocupada. No se modificó."
same "$orig" || err "El TP-Link cambió."
if [ ! -r "$sys/$orig/carrier" ] || ! cat "$sys/$orig/carrier" >/dev/null 2>&1; then
    ip link set dev "$orig" up || err "No se pudo activar el TP-Link."
fi
[ "$(cat "$sys/$orig/carrier" 2>/dev/null)" = 0 ] || err "El USB no está listo o ya tiene enlace. Comprueba wifi.sh estado."
if v4; then err "wlan1 ya tiene IP. Se conserva."; fi
tmp=$(mktemp -d /data/local/tmp/mirosta.XXXXXXXX) || err "No hay espacio temporal."
pid=''
changed=0
cleanup() {
    trap '' INT HUP TERM
    if [ -n "$pid" ]; then
        if [ -S "$tmp/ctrl/$n" ]; then
            "$cli" -p "$tmp/ctrl" -i "$n" terminate >/dev/null 2>&1 || :
        fi
        if [ "$(readlink "/proc/$pid/exe" 2>/dev/null)" = "$(readlink -f "$wpa")" ]; then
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
            ip link set dev "$orig" up && echo "TP-Link restaurado a $orig." || echo "Reconecta el USB."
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
    case "$(ask scan)" in OK|FAIL-BUSY) ;; *) err "El adaptador no pudo buscar redes. Reconecta el TP-Link.";; esac
    i=0
    while [ "$i" -lt 12 ]; do
        sleep 1; i=$((i+1))
        same "$orig" || err "USB desconectado."
        rows=$(ask scan_results) || err "Sin respuesta del cliente Wi-Fi."
        if [ "$i" -ge 2 ] && printf '%s\n' "$rows" | grep -q '^[[:xdigit:]][[:xdigit:]]:'; then break; fi
    done
    printf '%s\n' "$rows" | cut -f2-
    exit 0
fi
{
    printf 'ctrl_interface=%s/ctrl\nupdate_config=0\np2p_disabled=1\n' "$tmp"
    printf 'network={\n ssid=%s\n proto=RSN\n key_mgmt=WPA-PSK\n ieee80211w=1\n psk=%s\n}\n' "$nethex" "$keyhex"
} > "$tmp/net.conf" || err "No se pudo crear la configuración privada."
unset keyhex nethex
same "$orig" || err "Cambió el USB."
changed=1
ip link set dev "$orig" down || err "No se pudo bajar wlan1."
same "$orig" || err "Se perdió el USB."
if ip link set dev "$orig" name eth7; then
    n=eth7
    echo "TP-Link verificado. Nombre temporal eth7."
else
    echo "HyperOS rechazó el cambio de nombre. Se probará la asociación en wlan1."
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
    elif grep -q 'CTRL-EVENT-NETWORK-NOT-FOUND' "$f"; then echo "No se encontró una red compatible. Verifica el nombre exacto, 2.4 GHz y WPA2-Personal."
    else echo "Último estado WPA: ${state:-sin respuesta}."; fi
}
state=''
ok=0
i=0
while [ "$i" -lt 45 ]; do
    i=$((i+1))
    sleep 1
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
echo "ASOCIADO: el TP-Link completó WPA2. Esperando IP de Android..."
i=0
while [ "$i" -lt 30 ]; do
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
while same "$n" && kill -0 "$pid" 2>/dev/null; do sleep 2; done
sleep 1
if ! same "$n"; then exit 42; fi
echo "Terminó la sesión del TP-Link."
RADIO
)
decoder=$(cat <<'DECODER'
import sys,re
def clean(b):
    return "".join(ch if ch.isprintable() else "�" for ch in b.decode("utf-8","replace"))
def decode(b):
    def sub(m):
        v=m[1]
        if v.startswith(b"x"): return bytes.fromhex(v[1:].decode())
        return {b"n":b"\n", b"r":b"\r", b"t":b"\t", b"e":b"\x1b"}.get(v,v)
    return re.sub(rb'\\(x[\da-fA-F]{2}|[\\"nret])',sub,b)
seen={}
for row in sys.stdin.buffer:
    fields=row.rstrip(b"\n").split(b"\t",3)
    if len(fields)!=4: continue
    freq,power,flags,text=fields
    try: freq,power=int(freq),int(power)
    except ValueError: continue
    if not 2400<=freq<=2500 or not re.search(rb"\[(?:WPA2|RSN)-[^\]]*PSK",flags): continue
    ssid=decode(text)
    if not 1<=len(ssid)<=32 or not ssid.strip(b"\0 "): continue
    seen[ssid]=max(seen.get(ssid,-999),power)
for ssid,level in sorted(seen.items(),key=lambda item:-item[1]):
    dots="▂▄▆█" if level>=-55 else "▂▄▆·" if level>=-67 else "▂▄··" if level>=-78 else "▂···"
    print(ssid.hex()+"\t"+dots+"  "+clean(ssid))
DECODER
)
pretty() {
    printf '%s' "$1" | python -I -S -c 'import sys; print("".join(c if c.isprintable() else "�" for c in bytes.fromhex(sys.stdin.read()).decode("utf8","replace")))'
}
passkey() {
    python -I -S -c '
import getpass,hashlib,sys,warnings
warnings.simplefilter("error", getpass.GetPassWarning)
try:
    name=bytes.fromhex(sys.argv[1])
    while True:
        pw=getpass.getpass("  Contraseña (oculta)  ").encode()
        if not pw: sys.exit(1)
        if 8<=len(pw)<=63: break
        print("  Usa entre 8 y 63 bytes para WPA2.",file=sys.stderr)
    print(hashlib.pbkdf2_hmac("sha1",pw,name,4096,32).hex())
except (KeyboardInterrupt, EOFError, getpass.GetPassWarning):
    sys.exit("Cancelado.")
' "$1"
}
dialog() {
    local choices answer i num line
    while :; do
        echo '  Buscando redes con el TP-Link…'
        choices=$(su -c "op=menu
$radio" | python -I -S -c "$decoder") || fail 'No se pudo preparar la lista. Revisa el USB y la sesión anterior.'
        names=(); i=0
        title 'Redes compatibles'
        while IFS=$'\t' read -r hex line; do
            [[ $hex =~ ^([a-f0-9]{2}){1,32}$ ]] || continue
            names+=("$hex"); i=$((i+1))
            printf '  %s%2d%s   %s\n' "$accent" "$i" "$reset" "$line"
        done <<<"$choices"
        if (( ! i )); then echo '  Sin redes WPA2-Personal visibles.'; fi
        printf '\n  Número para conectar una vez\n  Número+ para recordar y reconectar (ej. 2+)\n  R  Actualizar     M  Escribir nombre     Q  Salir\n'
        echo '  + guarda una clave equivalente en Termux. Protégela como tu contraseña.'
        while :; do
            IFS= read -r -p '  Elegir  ›  ' answer || exit
            save=0
            case "$answer" in
              q|Q) exit 0;;
              r|R) break;;
              m|M|m+|M+)
                [[ $answer == *+ ]] && save=1
                IFS= read -r -p '  Nombre de red  ' line || exit
                nethex=$(printf '%s' "$line" | python -I -S -c 'import sys;print(sys.stdin.buffer.read().hex())')
                [[ $nethex =~ ^([0-9a-f]{2}){1,32}$ ]] || { echo '  Nombre inválido.'; continue; }
                return 0;;
            esac
            [[ $answer =~ ^[1-9][0-9]{0,2}[+]?$ ]] || { echo '  Elige un número de la lista.'; continue; }
            [[ $answer == *+ ]] && save=1
            num=${answer%+}
            (( num <= i )) || { echo '  Ese número no está en la lista.'; continue; }
            nethex=${names[num-1]}
            return 0
        done
    done
}
save_net() {
    local t
    t=$(mktemp "$folder/.guardar.XXXXXXXX") || return 1
    if chmod 600 "$t" && printf '%s\n%s\n' "$nethex" "$keyhex" >"$t" && mv -fT "$t" "$profile"; then
        echo '  Red preferida guardada en Termux.'
    else
        rm -f "$t"
        return 1
    fi
}
while :; do
    ready=$(su -c "$common
$prepare") || fail 'No se pudo verificar el adaptador.'
    case "$ready" in
        LOAD)
            loader=$HOME/miro_usb_v3/wifi.sh
            printf '%s  %s\n' 06ee094dada05066e1d5267b9e235c4c87ba294e7fa423749b35fda5cd89f083 "$loader" | sha256sum -c - >/dev/null || fail 'Se necesita el wifi.sh original de Miro_USB_v3.zip.'
            bash "$loader" || exit 1;;
        BUSY) echo '  El TP-Link ya está en uso. Para cambiar de red termina la sesión anterior con Ctrl+C.'; exit 0;;
        READY) ;;
        *) fail 'No se confirmó el adaptador.';;
    esac
    save=0
    nethex=; keyhex=
    if [[ $action != menu && -f $profile && ! -L $profile ]]; then
        { read -r nethex && read -r keyhex; } < "$profile" || fail 'Perfil incompleto. Usa antena olvidar.'
        [[ $nethex =~ ^([0-9a-f]{2}){1,32}$ && $keyhex =~ ^[0-9a-f]{64}$ ]] || fail 'Perfil no válido. Usa antena olvidar.'
        echo '  Usando tu red preferida. Para elegir otra usa antena menu.'
    else
        dialog
    fi
    title "$(pretty "$nethex")"
    if [[ -z $keyhex ]]; then keyhex=$(passkey "$nethex") || exit 1; fi
    printf '  Conectando mediante el TP-Link…\n'
    if printf '%s\n%s\n' "$nethex" "$keyhex" | su -c "op=connect
$radio" | while IFS= read -r msg; do
        case "$msg" in
          ASOCIADO:*) if [[ $save == 1 ]]; then save_net || echo '  No se guardó la red.'; fi
                      unset keyhex; echo '  ✓ Conexión Wi-Fi establecida';;
          'INTERNET:'*) title '✓ Internet validado por Android';;
          'IPv4 asignada'*) echo '  ✓ Dirección IP asignada';;
          'WPA:'*|'TP-Link verificado.'*|'Android menciona'*|'Hay ruta predeterminada'*|'Conectando al router'*) ;;
          *) printf '  %s\n' "$msg";;
        esac
    done; then rc=0; else rc=$?; fi
    unset keyhex
    case "$rc" in
        42) action=iniciar; echo '  Adaptador desconectado. Reconecta el USB o pulsa Ctrl+C.';;
        43) action=menu; echo '  Elige otra red o vuelve a introducir la contraseña.';;
        0|130|143) exit 0;;
        *) exit "$rc";;
    esac
done
