#!/data/data/com.termux/files/usr/bin/bash
# Antena Universal 4.0 · miro. Ejecutar como usuario normal de Termux.
set +x
set +a
set -euo pipefail
umask 077
unset config creds keyhex msg nethex
fail() { printf '  %s\n' "$*" >&2; exit 1; }
(( EUID != 0 )) || fail 'Abre una sesión normal de Termux.'
[[ $HOME == /data/data/com.termux/files/home ]] || fail 'Se necesita Termux en su ubicación estándar.'
dir=$HOME/antena4
motor=$dir/motor
folder=$HOME/.antena-miro
profile=$folder/preferida
action=${1:-iniciar}
filter=0
case "$action" in
    ayuda|-h|--help)
        cat <<'AYUDA'
  ANTENA 4   ·   Wi-Fi USB   ·   miro

  antena               Esperar USB y usar la red guardada
  antena menu          Cambiar de red o elegir la banda
  antena 5             Ver solo redes de 5 GHz
  antena 2             Ver solo redes de 2.4 GHz
  antena estado        Ver enlace e Internet sin desconectar
  antena detectar      Identificar el USB sin cargar módulos
  antena lista 7612    Buscar en el catálogo por ID o chip
  antena apagar        Cerrar la conexión de Antena 4
  antena olvidar       Borrar la preferencia local
  antena verificar     Revisar los archivos instalados
  antena volver        Recuperar el comando anterior
AYUDA
        exit;;
    2|5) filter=$action; action=menu;;
    iniciar|estado|menu|detectar|lista|apagar|olvidar|verificar|volver) ;;
    *) fail 'Usa antena ayuda para ver los comandos.';;
esac
[[ -d $dir && ! -L $dir && -d $motor && ! -L $motor ]] || fail 'Falta el paquete en ~/antena4.'
if [[ $action == verificar ]]; then
    (cd "$dir" && sha256sum --quiet -c SHA256SUMS) || fail 'Hay archivos modificados o incompletos.'
    (cd "$dir" && printf '%s  MOTOR.sha256\n' 0c8724adc5c46f31525b99af2565106d3c88b3589ee4e72ea87b3c2122d25477 | sha256sum --quiet -c - && sha256sum --quiet -c MOTOR.sha256) || fail 'Revisa la integridad del motor.'
    echo '  Archivos del paquete verificados.'
    python -I -S "$motor/comprobar.py"
    exit
fi
if [[ $action == volver ]]; then
    old=$PREFIX/bin/antena-v3
    [[ ! -L $old && -f $old ]] || fail 'No hay copia de la v3.'
    printf '%s  %s\n' ba9d9304084de4660855633e59433aa3d8f8d215c4a3a723c79765fdb01c8967 "$old" | sha256sum --quiet -c - || fail 'La copia cambió.'
    install -m 700 "$old" "$PREFIX/bin/.antena-restaurar.$$"
    mv -fT "$PREFIX/bin/.antena-restaurar.$$" "$PREFIX/bin/antena"
    echo '  Comando anterior restaurado. Cierra la sesión 4 con Ctrl+C. Para retirar los módulos reinicia.'
    exit
fi
[[ -d $folder && ! -L $folder ]] || mkdir -m 700 "$folder" || fail 'Revisa ~/.antena-miro'
chmod 700 "$folder"
if [[ $action == olvidar ]]; then
    rm -f -- "$profile"; echo '  Red preferida eliminada. La conexión activa se conserva.'; exit
fi
(cd "$dir" && printf '%s  MOTOR.sha256\n' 0c8724adc5c46f31525b99af2565106d3c88b3589ee4e72ea87b3c2122d25477 | sha256sum --quiet -c - && sha256sum --quiet -c MOTOR.sha256) || fail 'El motor de Antena cambió. Reinstala el paquete.'
command -v python >/dev/null || fail 'Falta Python de Termux.'
catalogo() { python -I -S "$motor/catalogo.py" "$@"; }
if [[ $action == lista ]]; then catalogo lista "${2:-}"; exit; fi
command -v su >/dev/null || fail 'No se encontró su.'
accent='' reset='' dim=''
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then accent=$'\033[1;36m'; reset=$'\033[0m'; dim=$'\033[2m'; fi
title() { printf '\n  %s%s%s\n' "$accent" "$*" "$reset"; }
title 'ANTENA   4    /    Wi-Fi USB'
printf '  %smiro    ·    2.4 y 5 GHz    ·    WPA2%s\n\n' "$dim" "$reset"
usb_code=$(cat "$motor/usb.sh")
radio_code=$(cat "$motor/radio.sh")
token=0
hidden=0
inventory() { su -c "$usb_code" </dev/null; }
if [[ $action == detectar ]]; then inventory | catalogo detectar; exit; fi
inspect() {
    local row
    row=$(inventory | catalogo elegir) || return 1
    read -r mode path key drv net label <<<"$row" || return 1
    [[ $mode == WAIT ]] && return 0
    [[ $mode =~ ^(LOAD|BOUND|READY|ACTIVE)$ && $path =~ ^[0-9]+-[0-9]+([.][0-9]+)*:[0-9]+[.][0-9]+$ &&
       $key =~ ^[a-f0-9]{4}:[a-f0-9]{4}$ && $drv =~ ^[a-zA-Z0-9_.-]+$ && $net =~ ^[a-zA-Z0-9_-]+$ ]] || fail 'Datos USB inesperados.'
}
radio_cmd() {
    [[ $1 =~ ^(estado|menu|connect)$ && $2 =~ ^[025]$ && $token =~ ^[0-9]+$ && $hidden =~ ^[01]$ ]] || return 2
    su -c "set -- $1 $path $key $drv $net $2 $token $hidden
$radio_code"
}
status() {
    case "$mode" in
        WAIT) echo '  No se detectó el adaptador por OTG.';;
        BOUND|LOAD) printf '  %s   ·   %s\n  Sin interfaz disponible aún.\n' "$key" "$label";;
        ACTIVE|READY) printf '  %s   ·   %s   ·   %s\n' "$key" "$label" "$drv"; radio_cmd estado 0 </dev/null;;
    esac
}
if [[ $action == estado ]]; then inspect || exit 1; status; exit; fi
[[ -t 0 && -t 2 ]] || fail 'Ejecuta antena desde una ventana de Termux.'
trap 'exit 130' INT TERM HUP
if [[ $filter == 5 ]]; then
    inspect || exit 1
    if [[ $mode != WAIT && ( $key == 2357:0109 || $drv == antena_n || $drv == mt7601u || $drv == rtw_8723du ) ]]; then
        fail 'Este adaptador solo admite 2.4 GHz. Para 5 GHz usa uno de doble banda.'
    fi
fi
# La exclusión se mantiene en el descriptor de Bash aunque termine Python.
[[ ! -L $folder/sesion ]] || fail 'Ruta de sesión no válida.'
exec 9>>"$folder/sesion"
lock() {
    python -I -S -c 'import fcntl,sys,time
end=time.monotonic()+int(sys.argv[1])
while True:
 try: fcntl.flock(9,fcntl.LOCK_EX|fcntl.LOCK_NB); break
 except BlockingIOError:
  if time.monotonic()>=end: sys.exit(1)
  time.sleep(0.2)' "$1"
}
if ! lock 0; then
    if [[ $action == iniciar ]]; then
        inspect || exit 1; status
        echo '  Ya hay una sesión. Para cambiar de red usa antena menu.'; exit
    fi
    [[ -f $folder/actual && ! -L $folder/actual ]] || fail 'Termina la operación que está abierta en la otra pestaña con Ctrl+C.'
    read -r prev <"$folder/actual" || fail 'No se pudo verificar la sesión.'
    [[ $prev =~ ^[0-9]{3,45}$ ]] || fail 'Sesión inválida.'
    echo '  Cerrando la conexión anterior de Antena 4…'
    : >"$folder/fin.$prev"
    if ! lock 12; then
        rm -f "$folder/fin.$prev"
        fail 'La sesión no respondió. Pulsa Ctrl+C en su pestaña.'
    fi
    rm -f "$folder/fin.$prev"
fi
rm -f "$folder/actual"
if [[ $action == apagar ]]; then
    echo '  No queda una sesión de Antena 4. Los módulos permanecen en memoria hasta reiniciar.'
    exit
fi
token=$$$RANDOM$RANDOM$RANDOM
finish() { rm -f "$folder/actual" "$folder/fin.$token"; }
trap finish EXIT
check_band() {
    if [[ $key == 2357:0109 || $drv == antena_n || $drv == mt7601u || $drv == rtw_8723du || $label == 'Realtek RTL8xxxU' || $label == 'MediaTek MT7601U' || $label == 'Realtek RTL8723DU' ]]; then
        only2=1
        [[ $filter != 5 ]] || fail 'Este USB solo admite 2.4 GHz. Para 5 GHz usa uno de doble banda.'
    else only2=0; fi
}
prepare() {
    local first ready attempt loader
    inspect || exit 1
    if [[ $mode == WAIT ]]; then
        echo '  Esperando un adaptador por OTG…   Ctrl+C para salir.'
        printf '%s\n' "$token" >"$folder/actual"
        su -c "set -- $token
$(cat "$motor/esperar.sh")" </dev/null || exit 1
        rm -f "$folder/actual"
        [[ ! -f $folder/fin.$token ]] || exit 0
        sleep 1
        inspect || exit 1
        [[ $mode != WAIT ]] || fail 'No se pudo identificar el USB. Reconecta y usa antena detectar.'
    fi
    check_band
    first="$path $key"
    if [[ $mode == LOAD ]]; then
        printf '  %s   ·   %s\n' "$key" "$label"
        echo '  Módulos externos experimentales sin firma del fabricante.'
        echo '  Pueden bloquear o reiniciar el teléfono. Guarda tu trabajo.'
        echo '  Solo en memoria. Sin cambios de arranque ni de SELinux.'
        IFS= read -r -p '  Escribe PROBAR para cargar  ›  ' ready || exit 1
        [[ $ready == PROBAR ]] || fail 'Carga cancelada.'
        inspect || exit 1
        [[ $mode == LOAD && "$path $key" == "$first" ]] || fail 'Cambió el USB. Vuelve a iniciar antena.'
        loader=$(cat "$motor/cargar.sh")
        catalogo plan "$key" | su -c "set -- $dir $path $key
$loader" || fail 'Carga detenida. Para revisar el USB usa antena detectar.'
        mode=BOUND
    fi
    for ((attempt=0; attempt<18; attempt++)); do
        [[ $mode == BOUND ]] || break
        sleep 1
        inspect || exit 1
        [[ "$path $key" == "$first" ]] || fail 'El adaptador se desconectó o cambió de puerto. Vuelve a iniciar antena.'
    done
    case "$mode" in
        READY)
            check_band
            printf '  %s   ·   %s\n  %s   ·   %s\n' "$key" "$label" "$drv" "$net"
            if [[ $label == 'USB con controlador del sistema' ]]; then
                echo '  El sistema ya ofrece una interfaz Wi-Fi USB. Se probará con nl80211.'
            fi;;
        ACTIVE)
            status
            echo '  La interfaz está ocupada. Usa Ctrl+C en la pestaña original o reconecta el USB.'
            exit 0;;
        *) fail 'El USB no creó una interfaz Wi-Fi utilizable. Usa antena detectar.';;
    esac
}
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
    local choices answer i num line rb hex
    local -a names bands
    while :; do
        echo '  Buscando redes con el USB…'
        choices=$(radio_cmd menu 0 </dev/null | python -I -S "$motor/redes.py" "$filter") || fail 'No se pudo preparar la lista. Revisa el USB y la sesión anterior.'
        names=(); bands=(); i=0
        title 'Redes compatibles'
        while IFS=$'\t' read -r hex rb line; do
            [[ $hex =~ ^([a-f0-9]{2}){1,32}$ ]] || continue
            names+=("$hex"); bands+=("$rb"); i=$((i+1))
            printf '  %s%2d%s   %s\n' "$accent" "$i" "$reset" "$line"
        done <<<"$choices"
        if (( ! i )); then echo '  Sin redes WPA2-Personal visibles con este filtro.'; fi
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
                band=$filter; hidden=1
                nethex=$(printf '%s' "$line" | python -I -S -c 'import sys;print(sys.stdin.buffer.read().hex())')
                [[ $nethex =~ ^([0-9a-f]{2}){1,32}$ ]] || { echo '  Nombre inválido.'; continue; }
                return 0;;
            esac
            [[ $answer =~ ^[1-9][0-9]{0,2}[+]?$ ]] || { echo '  Elige un número de la lista.'; continue; }
            [[ $answer == *+ ]] && save=1
            num=${answer%+}
            (( num <= i )) || { echo '  Ese número no está en la lista.'; continue; }
            hidden=0; nethex=${names[num-1]}; band=${bands[num-1]}
            return 0
        done
    done
}
save_net() {
    local t
    t=$(mktemp "$folder/.guardar.XXXXXXXX") || return 1
    if chmod 600 "$t" && printf '%s\n%s\n%s\n%s\n' "$nethex" "$keyhex" "$band" "$hidden" >"$t" && mv -fT "$t" "$profile"; then
        echo '  Red preferida guardada en Termux.'
    else
        rm -f "$t"
        return 1
    fi
}
while :; do
    prepare
    save=0; hidden=0
    band=$filter
    nethex=; keyhex=
    if [[ $action != menu && -f $profile && ! -L $profile ]]; then
        { read -r nethex && read -r keyhex && { read -r band || band=0; read -r hidden || hidden=0; }; } < "$profile" || fail 'Perfil incompleto. Usa antena olvidar.'
        [[ $nethex =~ ^([0-9a-f]{2}){1,32}$ && $keyhex =~ ^[0-9a-f]{64}$ && $band =~ ^[025]$ && $hidden =~ ^[01]$ ]] || fail 'Perfil no válido. Usa antena olvidar.'
        if [[ $band == 5 && $only2 == 1 ]]; then
            echo '  La preferencia es de 5 GHz y el USB es de 2.4 GHz.'
            keyhex=; band=0; dialog
        else
            echo '  Usando tu red preferida. Para elegir otra usa antena menu.'
        fi
    else
        dialog
    fi
    title "$(pretty "$nethex")"
    if [[ -z $keyhex ]]; then keyhex=$(passkey "$nethex") || exit 1; fi
    printf '  Conectando por USB…\n'
    printf '%s\n' "$token" >"$folder/actual"
    if printf '%s\n%s\n' "$nethex" "$keyhex" | radio_cmd connect "$band" | while IFS= read -r msg; do
        case "$msg" in
          ASOCIADO:*) if [[ $save == 1 ]]; then save_net || echo '  No se guardó la red.'; fi
                      unset keyhex; echo '  ✓ Conexión Wi-Fi establecida';;
          'INTERNET:'*) title '✓ Internet validado por Android';;
          'IPv4 asignada'*) echo '  ✓ Dirección IP asignada';;
          'WPA:'*|'USB verificado.'*|'Android menciona'*|'Hay ruta predeterminada'*|'Conectando al router'*) ;;
          *) printf '  %s\n' "$msg";;
        esac
        :
    done; then rc=0; else rc=$?; fi
    unset keyhex
    rm -f "$folder/actual"
    [[ ! -f $folder/fin.$token ]] || exit 0
    case "$rc" in
        42) action=iniciar; filter=0; echo '  Adaptador desconectado. Reconecta el USB o pulsa Ctrl+C.';;
        43) action=menu; echo '  Elige otra red o vuelve a introducir la contraseña.';;
        0|130|143) exit 0;;
        *) exit "$rc";;
    esac
done
