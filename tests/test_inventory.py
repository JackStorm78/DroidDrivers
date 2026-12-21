# SPDX-License-Identifier: GPL-2.0-only
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import otgwifi as usb


class Inventory(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)

    def add(self, code, number=0, product="vFFFFpABCD"):
        node = self.base / f"1-2.3:1.{number}"
        node.mkdir()
        alias = (f"usb:{product}d0200dc00dsc00dp00ic{code[:2]}"
                 f"isc{code[2:4]}ip{code[4:]}in{number:02X}")
        (node / "modalias").write_text(alias)
        return node

    def test_composite(self):
        self.add("E00101", 0, "v2357p0109")
        self.add("FFFFFF", 1, "v2357p0109")
        bt, wifi = usb.inventory(self.base)["interfaces"]
        self.assertEqual(bt["kind"], "Bluetooth-HCI")
        self.assertIsNone(bt["wifi_candidate"])
        self.assertEqual(wifi["wifi_candidate"], "rtl8xxxu")
        self.assertEqual(wifi["compatibility"], "untested")

    def test_uncatalogued_and_privacy(self):
        node = self.add("020600")
        (node / "driver").symlink_to(self.base / "cdc_ether")
        (node / "serial").write_text("PRIVATE")
        data = usb.inventory(self.base)
        row = data["interfaces"][0]
        self.assertEqual(row["kind"], "Ethernet-ECM")
        self.assertEqual(row["bound_driver"], "cdc_ether")
        self.assertEqual(row["wifi_match"], "unknown")
        self.assertNotIn("PRIVATE", json.dumps(data))
        self.assertNotIn(str(self.base), json.dumps(data))

    def test_partial(self):
        (self.add("010000") / "modalias").write_bytes(b"\xff")
        self.add("030000", 1)
        data = usb.inventory(self.base)
        self.assertEqual((data["visibility"], data["skipped"]), ("partial", 1))
        self.assertEqual(data["interfaces"][0]["kind"], "HID")

    def test_restricted(self):
        with patch.object(Path, "iterdir", side_effect=PermissionError):
            self.assertEqual(usb.inventory(self.base)["visibility"], "unreadable")

    def test_unknown_class(self):
        self.add("AB0000")
        self.assertEqual(usb.inventory(self.base)["interfaces"][0]["kind"], "unknown")
