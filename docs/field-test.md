# Field note · TP-Link 2357:0109

The built-in Wi-Fi was unreliable. The question was whether Android could
use an external radio for everyday traffic, even when the app was minimized.
The maintainer reported the following result on one physical setup.

| Component | Observed |
| --- | --- |
| Device | Xiaomi 24122RKC7C (miro), ARM64, 4 KiB pages |
| OS | Android 17, HyperOS OS4.0.4.0.XOMCNXM |
| Kernel | 6.6.118-android15-8-gf72a02f47f4b-abogki551678766-4k |
| USB | TP-Link 2357:0109, RTL8192EU, OTG |
| Driver | rtl8xxxu, local v3 build, root |
| Radio | WPA2-Personal at 2.4 GHz |
| Interface | External Wi-Fi interface temporarily named eth7 |
| Result | Associated, IPv4 assigned, Internet validated, USB selected as default |

Renaming the external interface let this Android build treat it as Ethernet.
An association alone says nothing about the default route. IPv4, Android
validation and the active default network were checked separately. Android
may treat Ethernet as unmetered.

This is a maintainer observation, not independent replication. No raw logs
or network identifiers are published. There is no 5 GHz result for this
adapter. The v4 connection manager, other drivers and other ROMs need their
own tests. A different kernel build can invalidate a previous result.

## Español

El adaptador externo permitió usar la red en un teléfono cuyo Wi-Fi interno
fallaba. Con el controlador v3 se observó asociación WPA2 de 2.4 GHz, IPv4,
validación de Internet y selección de la interfaz USB como red principal.
La interfaz temporal eth7 permitió que esta versión de Android la gestionara
como Ethernet. Android podría tratarla como una red sin límite de datos.

Es una observación del responsable del proyecto en un solo equipo. Falta
repetirla de forma independiente. No acredita la conexión con el gestor v4,
otras versiones de Android ni otros adaptadores. El TP-Link de esta prueba
solo admite 2.4 GHz.
