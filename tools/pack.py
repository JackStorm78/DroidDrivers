"""Produce the read-only download separately from the historical driver lab."""
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
FILES = ("otgwifi.py", "install.sh", "LICENSE", "catalog.tsv", "reports/observations.csv",
         "docs/field-test.md", "docs/offline.md")


def build(dest):
    with ZipFile(dest, "w") as archive:
        for name in FILES:
            entry = ZipInfo("otgwifi/" + name, (2026, 12, 21, 0, 0, 0))
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, (ROOT / name).read_bytes(), compress_type=ZIP_DEFLATED)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) == 2 else ROOT / "web/otgwifi.zip")
