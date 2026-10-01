#!/usr/bin/env python3
"""
Validates every Sigma rule in detections/sigma/ against our required-fields
schema (detections/schema.json), plus one extra check the JSON schema can't do
cleanly: every rule must carry at least one real MITRE ATT&CK technique tag
(attack.tXXXX). No technique tag = you don't actually know what you're catching.

Exits non-zero if anything fails, which makes the CI build go red.
"""

import sys
import re
import json
import datetime
from pathlib import Path

import yaml
from jsonschema import validate, ValidationError


def normalize(obj):
    """YAML turns 2026-09-30 into a date object; the Sigma spec writes dates
    unquoted, so coerce any date/datetime back to an ISO string before we
    schema-check it. Rule authors shouldn't have to remember to quote dates."""
    if isinstance(obj, (datetime.date, datetime.datetime)):
        return obj.isoformat()
    if isinstance(obj, dict):
        return {k: normalize(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [normalize(v) for v in obj]
    return obj

ROOT = Path(__file__).resolve().parent.parent
SIGMA_DIR = ROOT / "detections" / "sigma"
SCHEMA_FILE = ROOT / "detections" / "schema.json"

# matches tags like attack.t1059.001 or attack.t1110
TECHNIQUE_RE = re.compile(r"^attack\.t\d{4}(\.\d{3})?$", re.IGNORECASE)


def main() -> int:
    schema = json.loads(SCHEMA_FILE.read_text(encoding="utf-8"))
    rules = sorted(SIGMA_DIR.glob("*.yml")) + sorted(SIGMA_DIR.glob("*.yaml"))

    if not rules:
        print("No Sigma rules found in detections/sigma/ — nothing to validate.")
        return 0

    failures = 0
    for rule_path in rules:
        name = rule_path.name
        try:
            doc = yaml.safe_load(rule_path.read_text(encoding="utf-8"))
        except yaml.YAMLError as e:
            print(f"[FAIL] {name}: not valid YAML -> {e}")
            failures += 1
            continue

        # 1. required fields / types
        try:
            validate(instance=normalize(doc), schema=schema)
        except ValidationError as e:
            where = " -> ".join(str(p) for p in e.absolute_path) or "(root)"
            print(f"[FAIL] {name}: schema error at {where}: {e.message}")
            failures += 1
            continue

        # 2. at least one MITRE technique tag
        tags = doc.get("tags", [])
        if not any(TECHNIQUE_RE.match(str(t)) for t in tags):
            print(f"[FAIL] {name}: no MITRE technique tag (need e.g. attack.t1059.001)")
            failures += 1
            continue

        print(f"[ OK ] {name}")

    print("-" * 48)
    if failures:
        print(f"{failures} rule(s) failed validation.")
        return 1
    print(f"All {len(rules)} rule(s) passed validation.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
