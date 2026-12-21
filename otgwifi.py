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


def main(argv=None):
    parser = argparse.ArgumentParser(description="Android USB WiFi · local lookup / consulta local")
    parser.add_argument("id", nargs="?", help="VID:PID, e.g. 2357:0109")
    parser.add_argument("--alias", help="Linux USB interface modalias")
    parser.add_argument("--detect", action="store_true", help="Read visible USB IDs / consultar sysfs")
    parser.add_argument("--json", action="store_true", help="Machine-readable output")
    args = parser.parse_args(argv)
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
