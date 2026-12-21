"""Run on an ordinary computer. Never load kernel modules or start a radio."""
import csv
import hashlib
import io
import json
import re
import runpy
import subprocess
import sys
import tarfile
import tempfile
import unittest
import zipfile
from pathlib import Path

import otgwifi as usb
from tools import build_catalog, pack

ROOT = usb.ROOT
LAB = ROOT / "lab/miro"
MOTOR = LAB / "v4/motor"
DATA = json.loads((MOTOR / "catalogo.json").read_text(encoding="utf8"))
EXAMPLE = "usb:v2357p0109d0200dc00dsc00dp00icFFiscFFipFFin00"


class CatalogTest(unittest.TestCase):
    def test_every_alias_matches_the_source(self):
        rows = list(usb.records())
        self.assertEqual(len(rows), 539)
        self.assertEqual(len({x["driver"] for x in rows}), 14)
        self.assertEqual({r["usb_id"] for r in rows}, set(DATA["ids"]))
        for row in rows:
            key = row["usb_id"]
            module, alias = DATA["ids"][key]
            self.assertEqual(alias, row["pattern"])
            self.assertEqual(DATA["targets"][module]["driver"], row["driver"])
            self.assertEqual(DATA["targets"][module]["label"], row["family"])

    def test_full_alias_and_interface_selection(self):
        engine = runpy.run_path(str(MOTOR / "catalogo.py"))
        for key, (_, pattern) in DATA["ids"].items():
            v, p = key.upper().split(":")
            sub = "02" if "isc02" in pattern else "FF"
            alias = f"usb:v{v}p{p}d0200dc00dsc00dp00icFFisc{sub}ipFFin00"
            row = f"1-2:1.0 {key} {alias}"
            with self.subTest(key=key):
                self.assertEqual(usb.lookup(key, alias)["status"], "alias-match")
                self.assertEqual(engine["parse"](row + " - - 0 0")[0], "BLOCK")
                self.assertEqual(engine["parse"](row + " - - 0 1")[0], "LOAD")
                if "icFF" in pattern:
                    mismatch = alias.replace("icFF", "ic08")
                    self.assertEqual(usb.lookup(key, mismatch)["status"], "interface-mismatch")

    def test_ambiguous_ids_never_suggest_a_driver(self):
        self.assertEqual(len(usb.AMBIGUOUS), 5)
        self.assertEqual(usb.AMBIGUOUS, runpy.run_path(str(MOTOR / "catalogo.py"))["amb"])
        for key in usb.AMBIGUOUS:
            self.assertEqual(usb.lookup(key), {"usb_id": key, "status": "ambiguous"})

    def test_invalid_and_unknown(self):
        for bad in ("", "2:1", "2357:0109\n", "2357:0109;echo", "xxxx:xxxx"):
            with self.assertRaises(ValueError):
                usb.lookup(bad)
        with self.assertRaises(ValueError):
            usb.lookup("2357:0110", EXAMPLE)
        self.assertEqual(usb.lookup("ffff:ffff")["status"], "unknown")

    def test_reports_have_minimal_fields_and_evidence(self):
        seen = set()
        for row in usb.observations():
            self.assertEqual(set(row), set("usb_id device android kernel driver band association ipv4 validated default_network evidence".split()))
            self.assertTrue(re.fullmatch(r"docs/[a-z0-9-]+\.md", row["evidence"]))
            self.assertTrue((ROOT / row["evidence"]).is_file())
            for name in ("device", "driver", "android", "kernel", "band"):
                self.assertRegex(row[name], r"^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,35}$")
            for name in ("association", "ipv4", "validated", "default_network"):
                self.assertIn(row[name], {"yes", "no", "unknown"})
            key = tuple(row.values())
            self.assertNotIn(key, seen)
            seen.add(key)
        self.assertEqual(usb.lookup("2357:0109")["reports"][0]["device"], "miro")
        self.assertEqual(usb.lookup("0E8D:7612")["driver"], "mt76x2u")

    def test_synthetic_sysfs_devices_and_privacy(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            parent = base / "1-3.2"
            parent.mkdir()
            (parent / "idVendor").write_text("2357\n")
            (parent / "idProduct").write_text("0109")
            (parent / "serial").write_text("NEVER-PRINT")
            node = base / "1-3.2:1.0"
            node.mkdir()
            self.assertEqual(usb.detect(base), [])
            (node / "modalias").write_text(EXAMPLE)
            self.assertEqual(usb.detect(base)[0]["bound"], "none")
            (node / "driver").symlink_to(base / "rtl8xxxu")
            result = usb.detect(base)
            self.assertEqual(result[0]["bound"], "expected")
            self.assertNotIn("NEVER-PRINT", json.dumps(result))
            self.assertNotIn(tmp, json.dumps(result))
            (node / "modalias").write_text("unusable")
            self.assertEqual(usb.detect(base), [])

    def test_cli_exit_codes(self):
        for key, status in (("2357:0109", 0), ("ffff:ffff", 1), ("abc", 2)):
            result = subprocess.run([sys.executable, "-I", "-S", str(ROOT / "otgwifi.py"), key,
                                     "--json"], capture_output=True, cwd=ROOT.parent)
            self.assertEqual(result.returncode, status)
            if status != 2:
                self.assertEqual(json.loads(result.stdout)[0]["usb_id"], key)

    def test_dependency_order(self):
        self.assertEqual(len(DATA["modules"]), 38)
        slots = set()
        for name, target in DATA["targets"].items():
            loaded = set(target["base"])
            for module in target["order"]:
                self.assertNotIn(module, loaded)
                self.assertTrue(set(DATA["modules"][module]["deps"]) <= loaded)
                loaded.add(module)
            self.assertEqual(name, target["order"][-1])
            for slot, _, _, _ in target["images"]:
                self.assertNotIn(slot, slots)
                slots.add(slot)
        self.assertEqual(len(slots), 26)

    def test_historical_engine_integrity(self):
        for line in (LAB / "v4/MOTOR.sha256").read_text().splitlines():
            expected, name = line.split()
            self.assertEqual(hashlib.sha256((LAB / "v4" / name).read_bytes()).hexdigest(), expected)

    def test_driver_archive_contains_only_source(self):
        archive = LAB / "drivers.tar.xz"
        self.assertEqual(hashlib.sha256(archive.read_bytes()).hexdigest(),
                         "e2c5ae76ee2b3254e478d8586ed5a00be9d0b4ad03cb0485435604e6467f17d7")
        with tarfile.open(archive) as sources:
            for member in sources:
                path = Path(member.name)
                self.assertFalse(path.is_absolute() or ".." in path.parts)
                self.assertTrue(member.isdir() or member.isfile())
                if member.isfile():
                    self.assertTrue(path.suffix in {".c", ".h", ".inc", ".sh", ".config", ".miro", ".py"}
                                    or path.name in {"Makefile", "Kconfig", "COPYING"})
                    self.assertNotIn(b"\0", sources.extractfile(member).read())

    def test_web_snapshot_matches(self):
        self.assertEqual(build_catalog.render(), (ROOT / "web/catalog.js").read_text(encoding="utf8"))

    def test_download_is_read_only_lookup(self):
        buf = io.BytesIO()
        pack.build(buf)
        with zipfile.ZipFile(buf) as zf:
            self.assertEqual(len(zf.namelist()), 7)
            self.assertFalse(any("lab/" in path for path in zf.namelist()))
            self.assertIsNone(zf.testzip())
            with tempfile.TemporaryDirectory() as tmp:
                zf.extractall(tmp)
                out = subprocess.check_output([sys.executable, "-I", "-S", "otgwifi/otgwifi.py",
                                               "2357:0109", "--json"], cwd=tmp)
                self.assertEqual(json.loads(out)[0]["driver"], "rtl8xxxu")


if __name__ == "__main__":
    unittest.main()
