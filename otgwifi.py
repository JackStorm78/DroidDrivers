"""Read-only USB Wi-Fi identification. Python 3.9+, standard library only."""
# SPDX-License-Identifier: GPL-2.0-only
import argparse
import csv
import fnmatch
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SYSFS = Path("/sys/bus/usb/devices")
AMBIGUOUS = {"7392:b711", "148f:760a", "0471:2126", "050d:7050", "13b1:0043"}
ID = re.compile(r"[0-9a-f]{4}:[0-9a-f]{4}")
ALIAS = re.compile(
    r"usb:v([\da-f]{4})p([\da-f]{4})d[\da-f]{4}dc[\da-f]{2}dsc[\da-f]{2}"
    r"dp[\da-f]{2}ic[\da-f]{2}isc[\da-f]{2}ip[\da-f]{2}in[\da-f]{2}", re.I | re.ASCII
)


def records():
    with (ROOT / "catalog.tsv").open(encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle, delimiter="\t"):
            yield {"usb_id": row["USB"], "driver": row["Controlador"],
                   "family": row["Familia"], "pattern": row["Alias Linux"]}


def observations():
    with (ROOT / "reports/observations.csv").open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def lookup(key, alias=None):
    key = key.lower()
    if not ID.fullmatch(key):
        raise ValueError("VID:PID required / Usa VID:PID (2357:0109)")
    if alias is not None:
        match = ALIAS.fullmatch(alias)
        if not match or ":".join(match.groups()).lower() != key:
            raise ValueError("Inconsistent modalias / El alias no corresponde al ID")
    result = {"usb_id": key, "status": "ambiguous" if key in AMBIGUOUS else "unknown"}
    row = next((rec for rec in records() if rec["usb_id"] == key), None)
    if not row or key in AMBIGUOUS:
        return result
    if alias and not fnmatch.fnmatchcase(alias.lower(), row["pattern"].lower()):
        return dict(result, status="interface-mismatch")
    return dict(row, status="alias-match" if alias else "id-only",
                reports=[r for r in observations() if r["usb_id"] == key])


def detect(base=SYSFS):
    """Read device attributes only. Never return serials, MACs or host paths."""
    visible = []
    for node in sorted(base.iterdir()):
        if not re.fullmatch(r"\d+-\d+(?:\.\d+)*:\d+\.\d+", node.name):
            continue
        parent = base / node.name.split(":")[0]
        try:
            key = ":".join((parent / field).read_text("ascii").strip().lower()
                           for field in ("idVendor", "idProduct"))
            if not ID.fullmatch(key) or key.startswith("1d6b:"):
                continue
            alias = (node / "modalias").read_text("ascii").strip()
            info = lookup(key, alias)
            if info["status"] == "unknown":
                continue
            try:
                driver = Path(os.readlink(node / "driver")).name
                info["bound"] = "expected" if driver == info.get("driver") else "other"
            except FileNotFoundError:
                info["bound"] = "none"
            except OSError:
                info["bound"] = "unreadable"
            if info not in visible:
                visible.append(info)
        except (OSError, ValueError):
            continue
    return visible


# USB-IF interface descriptors. Keep vendor-specific interfaces unclassified.
CLASSES = {"01": "audio", "02": "communications", "03": "HID", "06": "image",
           "07": "printer", "08": "storage", "0a": "CDC-data", "0e": "video",
           "e0": "wireless", "ff": "vendor-specific"}
PROTOCOLS = {"e00101": "Bluetooth-HCI", "020600": "Ethernet-ECM",
             "020d00": "network-NCM", "e00103": "RNDIS"}
INTERFACE = re.compile(r"ic(..)isc(..)ip(..)in(..)$", re.I)


def inventory(base=SYSFS):
    """Inventory by interface. A kernel binding alone cannot prove usability."""
    result = {"interfaces": [], "skipped": 0, "visibility": "visible-only"}
    try:
        nodes = sorted(base.iterdir())
    except OSError:
        return dict(result, visibility="unreadable")
    for node in nodes:
        if not re.fullmatch(r"\d+-\d+(?:\.\d+)*:\d+\.\d+", node.name):
            continue
        try:
            alias = (node / "modalias").read_text("ascii").strip()
        except (OSError, UnicodeError):
            alias = ""
        match = ALIAS.fullmatch(alias)
        if not match:
            result["skipped"] += 1
            continue
        key = ":".join(match.groups()).lower()
        cls, sub, proto, number = INTERFACE.search(alias.lower()).groups()
        code = cls + sub + proto
        wifi = lookup(key, alias)
        try:
            bound = Path(os.readlink(node / "driver")).name
            if not re.fullmatch(r"[\w.-]{1,64}", bound, re.ASCII):
                bound = "unreadable"
        except FileNotFoundError:
            bound = "none"
        except OSError:
            bound = "unreadable"
        result["interfaces"].append({
            "usb_id": key, "interface": number, "class_code": code,
            "kind": PROTOCOLS.get(code, CLASSES.get(cls, "unknown")),
            "bound_driver": bound, "wifi_match": wifi["status"],
            "wifi_candidate": wifi.get("driver"), "compatibility": "untested",
        })
    if result["skipped"]:
        result["visibility"] = "partial"
    return result


def show_inventory(data, as_json):
    if as_json:
        print(json.dumps(data, indent=2))
    else:
        print("USB ·", data["visibility"], "· skipped / omitidas:", data["skipped"])
        for row in data["interfaces"]:
            print("{usb_id} #{interface} · {kind} · driver: {bound_driver} · "
                  "Wi-Fi: {wifi_match}".format(**row), row["wifi_candidate"] or "")
        if data["interfaces"]:
            print("Compatibility untested / Compatibilidad sin probar en este equipo.")
        else:
            print("No visible interfaces / Sin interfaces visibles. Android puede limitar el acceso.")
    if data["visibility"] == "unreadable":
        return 2
    return 0 if data["interfaces"] else 1


def main(argv=None):
    parser = argparse.ArgumentParser(description="DroidDrivers · local lookup / consulta local")
    parser.add_argument("id", nargs="?", help="VID:PID, e.g. 2357:0109")
    parser.add_argument("--alias", help="Linux USB interface modalias")
    parser.add_argument("--detect", action="store_true", help="Read visible USB IDs / consultar sysfs")
    parser.add_argument("--json", action="store_true", help="Machine-readable output")
    parser.add_argument("--inventory", action="store_true", help="Inventory visible USB interfaces")
    args = parser.parse_args(argv)
    if args.inventory:
        if args.id is not None or args.alias is not None or args.detect:
            parser.error("--inventory accepts only --json / Solo admite --json")
        return show_inventory(inventory(), args.json)
    if bool(args.id) == args.detect or (args.alias is not None and args.detect):
        parser.error("Choose VID:PID or --detect / Elige un ID o --detect")
    try:
        rows = detect() if args.detect else [lookup(args.id, args.alias)]
    except OSError:
        print("Cannot read local files / Acceso limitado. Prueba con VID:PID.", file=sys.stderr)
        return 2
    except ValueError as exc:
        parser.error(str(exc))
    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=2))
    elif not rows:
        print("No visible matches. Android may restrict sysfs. Try a USB ID.")
        print("Sin coincidencias visibles. Android puede restringir sysfs. Prueba con un ID.")
    else:
        for row in rows:
            print(row["usb_id"], "·", row["status"], "·", row.get("driver", "—"),
                  row.get("family", ""))
            if "bound" in row:
                print("Driver binding / enlace:", row["bound"])
            for report in row.get("reports", []):
                print("Report / prueba:", report["device"], report["kernel"],
                      report["band"], "GHz · IPv4", report["ipv4"])
        print("A match does not prove compatibility. / Una coincidencia no confirma compatibilidad.")
    return 0 if any(r["status"] in ("id-only", "alias-match") for r in rows) else 1


if __name__ == "__main__":
    raise SystemExit(main())
