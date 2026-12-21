# DroidDrivers · Plan de desarrollo / Roadmap

## 1 · Inventario local / Local inventory

Run `python -I -S otgwifi.py --inventory --json` in the project directory. Python 3.9+ is sufficient. The tool reads interface aliases and driver symlinks locally. It never requests root, downloads code or activates a radio.

| Campo / Field | Interpretación / Meaning |
| --- | --- |
| visibility | visible-only = Android puede ocultar interfaces / Android may hide interfaces. partial = algunas lecturas fallaron / some reads failed. unreadable = no se pudo listar USB / USB listing failed. |
| class_code | Clase, subclase y protocolo en hexadecimal / hex class, subclass and protocol per [USB-IF](https://www.usb.org/defined-class-codes). |
| bound_driver | Enlace actual de Linux / current Linux binding. none = sin enlace visible / no visible binding. |
| wifi_candidate | Coincidencia del catálogo Wi-Fi / Wi-Fi catalog match. |
| compatibility | untested = el inventario no prueba el funcionamiento / inventory alone cannot prove usability. |

Exit codes / Códigos de salida: 0 = interfaces, 1 = sin resultados visibles / no visible results, 2 = error de acceso o uso / access or usage error.
Zero results may reflect Android restrictions. Un resultado vacío puede deberse a restricciones de Android.

## 2 · Perfil del teléfono / Host checks

Antes de ofrecer módulos, verificar arquitectura, versión de kernel, KMI, símbolos, firma, dependencias y firmware. Bloquear la activación cuando falte evidencia.
Check architecture, kernel release, KMI, symbols, signatures, dependencies and firmware. Block activation when evidence is incomplete.

## 3 · Piloto con root / Root pilot

Repetir la conexión TP-Link 2357:0109 en miro. Exigir consentimiento, paquete verificado y prueba de recuperación. Medir IP, red predeterminada y desconexión sin cambios de arranque.
Reproduce the TP-Link test on miro with explicit consent, verified packages and tested recovery. Validate IP, default route and disconnect without boot changes.

## 4 · Más hardware / More hardware

Probar Ethernet y USB serial antes de integrar Bluetooth con los servicios de Android. Registrar por separado los resultados de cada teléfono, kernel y revisión USB.
Test Ethernet and USB serial before Bluetooth integration. Record results per phone, kernel and USB revision.
