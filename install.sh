#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
(( EUID != 0 )) || { echo 'Use a normal Termux session / Abre Termux sin su.' >&2; exit 1; }
: "${PREFIX:?Run in Termux / Ejecuta en Termux}"
[[ $PREFIX == /data/data/com.termux/files/usr ]] || { echo 'Standard Termux only.' >&2; exit 1; }
dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
[[ $dir == "$HOME/"* ]] || { echo 'Clone inside Termux HOME.' >&2; exit 1; }
target=$PREFIX/bin/otgwifi
[[ ! -e "$target" && ! -L "$target" ]] || { echo 'otgwifi exists. No changes.' >&2; exit 1; }
python -I -S "$dir/otgwifi.py" 2357:0109 >/dev/null
umask 077
tmp=$(mktemp "$PREFIX/bin/.otgwifi.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
printf '#!%s/bin/bash\nexec %q -I -S %q "$@"\n' "$PREFIX" "$PREFIX/bin/python" "$dir/otgwifi.py" > "$tmp"
chmod 700 "$tmp"
set -C
cat "$tmp" >"$target"
chmod 700 "$target"
echo 'Ready / Listo · otgwifi 2357:0109'
