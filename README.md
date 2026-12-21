# DroidDrivers

[![Tests](https://github.com/JackStorm78/DroidDrivers/actions/workflows/tests.yml/badge.svg)](https://github.com/JackStorm78/DroidDrivers/actions/workflows/tests.yml) · [GPL-2.0-only](LICENSE) · [0.1.0](CHANGELOG.md)

**Identify USB interfaces on Android and check Wi-Fi driver matches offline.**

[Search the catalog](https://android-usb-wifi.drawntiger64.chatgpt.site) · [Español](README.es.md) · [Field test](docs/field-test.md) · [Contribute](CONTRIBUTING.md) · [Changes](CHANGELOG.md)

When the built-in Wi-Fi on a phone became unreliable, a TP-Link adapter and an OTG cable got it online. The difficult part was getting Android to use that connection as the default. This project records that setup and helps others identify their hardware before experimenting.

| What we know | Evidence |
| --- | --- |
| 539 USB IDs across 14 driver targets | [Linux USB aliases](catalog.tsv) from the local driver builds |
| One documented connection | [2357:0109](https://android-usb-wifi.drawntiger64.chatgpt.site/#2357:0109) on a rooted Xiaomi miro, Android 17, rtl8xxxu v3, WPA2 at 2.4 GHz |
| Five ambiguous IDs | Excluded from automatic selection |
| Other adapters, 5 GHz and the v4 manager | Hardware testing needed |

## Experimental USB inventory

Plug in a USB accessory and run `python -I -S otgwifi.py --inventory` from this checkout. Add `--json` for a local report. Use main or the website download for this feature. The historical 0.1.0 ZIP preserves the original lookup.

See each visible interface, its USB class, the bound Linux driver and potential Wi-Fi catalog matches. Bluetooth HCI, Ethernet ECM, audio and other descriptors are recognized. Usability on Android still requires a hardware test. [Roadmap and limits](docs/roadmap.md).

## Look up an adapter

The public tool **identifies adapters**. It does not install drivers or connect a phone to Wi-Fi. It runs offline with Python 3.9+ and needs no root privileges.

```sh
# Termux
pkg install git python
cd ~
git clone https://github.com/JackStorm78/DroidDrivers.git
cd DroidDrivers
python -I -S otgwifi.py 2357:0109
```

Example output from the original TP-Link lookup

```text
2357:0109 · id-only · rtl8xxxu TP-Link RTL8192EU · v3 original
Report / prueba: miro 6.6.118 2.4 GHz · IPv4 yes
```

Run `bash install.sh` once in standard Termux to use `otgwifi 2357:0109` from any folder. Keep the checkout in place. The shortcut leaves any existing `antena` command alone. [Offline instructions](docs/offline.md)

| Command | Use |
| --- | --- |
| `otgwifi --detect` | Look for known USB interfaces visible in sysfs. Android can restrict access. |
| `otgwifi 0e8d:7612 --json` | Get a machine-readable list of candidates and reports. |
| `otgwifi 2357:0109 --alias 'usb:v2357p0109d0200dc00dsc00dp00icFFiscFFipFFin00'` | Check a full interface alias instead of relying on the product ID alone. |

An ID match is a lead. Even a matching interface alias cannot establish kernel compatibility, firmware availability or Internet access. Exit codes are 0 for a candidate, 1 for no usable match and 2 for bad input or a read error.

## Connection research

The [miro lab](lab/miro/README.md) preserves the original connection managers, USB selection logic and Linux driver sources. These are device-specific research materials. No precompiled kernel modules, firmware blobs or saved Wi-Fi profiles are distributed. Do not run experimental scripts on a daily driver.

## Help verify a second setup

**Open tasks** · [Reproduce the TP-Link result](https://github.com/JackStorm78/DroidDrivers/issues/1) · [Test composite USB interfaces](https://github.com/JackStorm78/DroidDrivers/issues/2) · [Improve Android detection messages](https://github.com/JackStorm78/DroidDrivers/issues/3)

The most useful next result is an independent test of **2357:0109** or a different revision with a documented USB ID. Failures are useful too. [Open a hardware report](https://github.com/JackStorm78/DroidDrivers/issues/new?template=hardware.yml) or [add a reproducible case](CONTRIBUTING.md). Never post raw network logs.

Run `bash tools/check.sh` for offline tests. To regenerate the static site, run `python3 tools/build_catalog.py` and `python3 tools/pack.py`, then open `web/index.html`. No network or hardware is required for tests.

[GPL-2.0-only](LICENSE) for original project code. See [source provenance](lab/miro/README.md) for third-party notices.
