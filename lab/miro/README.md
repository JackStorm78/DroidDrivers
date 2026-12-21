# miro · Connection research / Investigación de conexión

**Source archive for review.** The public installer never invokes these files.
The scripts reference a historical, device-specific installation that is
absent from this checkout. They can request root, change the USB interface,
load a module or store a reusable Wi-Fi key when combined with external files.
An incompatible kernel module can crash the phone. Review as source only.

**Archivo de investigación.** El instalador público no ejecuta estos archivos.
Los prototipos dependen de una instalación previa para una compilación exacta
de miro. Pueden solicitar root, cambiar la interfaz USB, cargar módulos o
guardar una clave equivalente a la contraseña. Un módulo incompatible puede
reiniciar el teléfono. Consulta el código sin ejecutarlo en tu equipo.

## Map of the original work

| Path | Purpose |
| --- | --- |
| v3/antena.bash | TP-Link session, WPA2 menu, preferred network, link and Android validation |
| v3/wifi.bash | Device checks and temporary rtl8xxxu loading for the original build |
| v4/antena.bash | Experimental adapter selection, band filtering and session coordination |
| v4/motor/ | USB discovery, alias matching, dependency planning, connection and validation |
| v4/MOTOR.sha256 | Original checksums for the eight engine files |
| drivers.tar.xz | 436 source and build files from the two local driver trees |
| licenses/ | License texts accompanying those sources |

The original v3 loader comment was anonymized. The historical scripts use
their original names internally. Module fragments, external firmware, live
profiles and private logs are omitted. The lab's comprobar.py expects the
old binary package. Use the repository test suite for this source edition.

## Reviewing the drivers

From this directory, inspect the archive with `tar -tJf drivers.tar.xz`.
Extract into a **new** directory outside the checkout. Both source trees use
the names v3 and v4. Archive SHA-256 follows.

```text
e2c5ae76ee2b3254e478d8586ed5a00be9d0b4ad03cb0485435604e6467f17d7
```

The original target was ARM64, 4096-byte pages, HyperOS OS4.0.4.0.XOMCNXM,
kernel 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k. Build inputs
included Android Clang r510928, LLD 18, llvm-strip 19, Kbuild and generated
headers for that target. The included Module.symvers.miro tables are partial.
A complete vendor vmlinux and symbol table were unavailable. The archive is
not a standalone or bit-reproducible build.

Changes include a local firmware delivery module, a separate rtl8xxxu
target for 2357:0109, alias exclusions, and adaptations for the target Wi-Fi
ABI. The original driver builds were checked against the catalog offline.
A successful static check is not a device test.

## Origins and notices

- [Linux 6.6.118 source](https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.6.118.tar.xz)
- [Android Common Kernel](https://android.googlesource.com/kernel/common/+/refs/tags/android15-6.6-2026-01_r1/)
- [Android kernel modules](https://source.android.com/docs/core/architecture/kernel/modules)
- [Upstream peripheral firmware reference](https://kernel.googlesource.com/pub/scm/linux/kernel/git/firmware/linux-firmware/+/refs/tags/20260309/)

The archive preserves upstream authors, notices, SPDX identifiers and COPYING
files. Individual files retain their stated GPL, ISC or dual-license terms.
The TSV is derived from USB module alias metadata. Product names identify
hardware only. This project is independent of the device and chipset vendors.
