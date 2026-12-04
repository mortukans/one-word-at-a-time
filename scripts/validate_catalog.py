#!/usr/bin/env python3
"""Validate the bundled catalog (stub until content lands; replaced in Phase 2)."""
import json
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent / "app" / "OneWordAtATime" / "Resources" / "Content"
cat = root / "catalog.json"
if not cat.exists():
    print("catalog.json not present yet (bootstrap phase) - skipping")
    sys.exit(0)
json.loads(cat.read_text(encoding="utf-8"))
print("catalog.json parses")
