"""Rebuild the portable, offline catalog. Run at the repository root."""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import otgwifi


def render():
    payload = {
        "devices": [[r["usb_id"], r["driver"], r["family"]] for r in otgwifi.records()],
        "excluded": sorted(otgwifi.AMBIGUOUS),
        "reports": otgwifi.observations(),
    }
    return "const catalog = " + json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + ";\n"


if __name__ == "__main__":
    path = otgwifi.ROOT / "web/catalog.js"
    if "--check" in sys.argv:
        if render() != path.read_text(encoding="utf-8"):
            sys.exit("Stale catalog. Run python3 tools/build_catalog.py")
    else:
        path.write_text(render(), encoding="utf-8")
