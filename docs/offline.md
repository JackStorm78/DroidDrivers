# DroidDrivers · Offline lookup / Consulta local

Python 3.9+ · GPL-2.0-only · https://github.com/JackStorm78

Extract the archive inside your Termux home. Run these commands from the
extracted otgwifi folder. Use python3 on Linux if needed.

En Termux, extrae el ZIP dentro de tu carpeta personal. Ejecuta estos
comandos desde la carpeta otgwifi. En Linux puedes usar python3.

    python -I -S otgwifi.py 2357:0109
    python -I -S otgwifi.py 0e8d:7612 --json
    python -I -S otgwifi.py --detect
    python -I -S otgwifi.py --inventory

Optional shortcut in standard Termux / Atajo opcional en Termux estándar

    bash install.sh
    otgwifi 2357:0109

Keep this folder in place. To uninstall only the shortcut created here,
remove "$PREFIX/bin/otgwifi". The installer refuses to replace existing files.

Conserva la carpeta. Para quitar el acceso que creaste aquí, borra únicamente
"$PREFIX/bin/otgwifi". El instalador respeta los comandos existentes.

The catalog is derived from USB aliases in local Linux 6.6.118 driver builds.
The driver name is a candidate. Android may restrict sysfs. No root, network
traffic, SSID collection, Wi-Fi configuration or module loading is needed.

Los datos proceden de los alias USB de compilaciones locales de controladores
Linux 6.6.118. El nombre del controlador es una pista. Android puede limitar
el acceso a sysfs. La consulta funciona sin root, sin enviar datos, sin leer
nombres de red y sin instalar controladores. El archivo field-test.md
describe el único montaje con conexión documentada.
