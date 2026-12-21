# Progress / Avances

## DroidDrivers · main · 2026-12-21

- Added a local USB interface inventory, driver binding checks and five synthetic tests.
- Inventario USB local con clases de interfaz y diagnóstico de acceso limitado. Sin instalación de módulos.

## 0.1.0 · 2026-12-21

- Released a bilingual USB catalog with local search, shareable ID links and an offline Python download.
- Added a read-only Termux shortcut, full alias checks, JSON output and a sysfs reader with no serial or MAC output.
- Preserved the v3/v4 connection source and two driver source trees. Verified the original catalog against 38 module artifacts and 26 firmware references before separating the source edition.
- Published the first field note and separated measured results from catalog matches.

La primera edición pública reúne el buscador, el catálogo, el informe físico y las fuentes de investigación. El número 0.1.0 identifica esta edición pública. Las versiones v3 y v4 pertenecen a los prototipos anteriores.

## Earlier prototypes / Prototipos anteriores

- **ANTENA v3** · One reported connection on miro with TP-Link 2357:0109, 2.4 GHz, WPA2-Personal, IPv4 and validated default network.
- **ANTENA v4** · Experimental multi-adapter selection, dependency checks, preferred networks and 2.4/5 GHz filters. Physical validation pending.

## Next / Pendiente

1. Reproduce the v3 result independently with a recorded hardware revision.
2. Distinguish restricted sysfs from an empty USB bus in more Android builds.
3. Record the first independently tested dual-band adapter.
4. Document reproducible, device-specific driver builds before considering binary distribution.

For each new result, link the evidence and affected versions here. Keep unverified claims out of the measured results.
