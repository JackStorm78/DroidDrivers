# DroidDrivers

[![Tests](https://github.com/JackStorm78/DroidDrivers/actions/workflows/tests.yml/badge.svg)](https://github.com/JackStorm78/DroidDrivers/actions/workflows/tests.yml) · [GPL-2.0-only](LICENSE) · [0.1.0](CHANGELOG.md)

[Buscador de adaptadores](https://android-usb-wifi.drawntiger64.chatgpt.site) · [English](README.md) · [Prueba física](docs/field-test.md) · [Cómo colaborar](CONTRIBUTING.md) · [Avances](CHANGELOG.md)

El Wi-Fi interno de un teléfono fallaba. Con un adaptador TP-Link por OTG logramos que Android se conectara a la red y usara el USB como conexión principal. Este proyecto conserva el trabajo de ANTENA y permite averiguar qué controlador corresponde a cada adaptador.

## Inventario USB experimental

Conecta un accesorio por OTG y ejecuta `python -I -S otgwifi.py --inventory` desde la carpeta del proyecto. Agrega `--json` si necesitas un informe local. Esta función está en la rama principal y en la descarga web de DroidDrivers. El ZIP histórico 0.1.0 conserva el buscador original.

El inventario distingue las interfaces de un mismo accesorio. Muestra la clase USB, el controlador que usa Linux y posibles coincidencias del catálogo Wi-Fi. Reconoce descriptores de Bluetooth HCI, Ethernet ECM, audio y otras clases. El funcionamiento en Android requiere una prueba aparte. [Plan y límites](docs/roadmap.md).

## Qué puedes usar hoy

El **buscador sin root** identifica adaptadores. Funciona sin Internet una vez descargado. No instala controladores ni cambia tu conexión. Necesitas Python 3.9 o posterior. En Termux ejecuta lo siguiente.

```sh
pkg install git python
cd ~
git clone https://github.com/JackStorm78/DroidDrivers.git
cd DroidDrivers
bash install.sh
otgwifi 2357:0109
```

Conserva la carpeta. El instalador crea el comando corto `otgwifi` y respeta tu instalación de `antena`. También puedes ejecutar `python -I -S otgwifi.py 2357:0109` sin instalar el acceso directo.

- `otgwifi --detect` busca interfaces USB conocidas que Android permita leer. Si no aparecen, introduce el ID manualmente.
- `otgwifi 0e8d:7612 --json` muestra los resultados en formato JSON.
- `id-only` indica coincidencia de fabricante y producto. Con `--alias` también se compara la interfaz USB. Incluso una coincidencia completa requiere pruebas físicas.
- `ambiguous` indica que el ID no basta para seleccionar un controlador. `unknown` significa que el ID no figura en este catálogo.

## Qué se ha probado

Hay **539 identificadores USB y 14 controladores** en el [catálogo](catalog.tsv). Solo está documentada una conexión física con el TP-Link 2357:0109, el controlador rtl8xxxu v3 y un Xiaomi miro con Android 17 y root. Funcionaron la asociación WPA2 de 2.4 GHz, la asignación de IPv4, la validación de Internet y la selección del USB como red principal.

El [laboratorio](lab/miro/README.md) conserva el código de conexión, la selección de adaptador y las fuentes de los controladores. El gestor v4, los demás adaptadores y la banda de 5 GHz siguen pendientes de pruebas físicas. El paquete público no incluye módulos compilados, firmware ni redes guardadas. Evita ejecutar los prototipos en tu teléfono de uso diario.

## Cómo ayudar

**Tareas abiertas** · [Repetir la prueba del TP-Link](https://github.com/JackStorm78/DroidDrivers/issues/1) · [Probar interfaces USB compuestas](https://github.com/JackStorm78/DroidDrivers/issues/2) · [Mejorar la detección en Android](https://github.com/JackStorm78/DroidDrivers/issues/3)

[Documenta tu adaptador](https://github.com/JackStorm78/DroidDrivers/issues/new?template=hardware.yml), incluso si solo lograste detectarlo. Puedes escribir en español. Omite nombres de red, direcciones, números de serie y claves. Para enviar una mejora consulta la [guía de contribución](CONTRIBUTING.md).

Las pruebas locales se ejecutan con `bash tools/check.sh`. El código propio se distribuye bajo [GPL-2.0-only](LICENSE). Los componentes externos conservan sus licencias y avisos.
