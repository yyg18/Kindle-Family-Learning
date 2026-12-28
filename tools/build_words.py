#!/usr/bin/env python3
"""Generate a local Lua vocabulary table from a UTF-8 CSV that you may use."""
import argparse
import csv
from pathlib import Path

FIELDS = ("id", "grade", "term", "unit", "unit_order", "word",
          "meaning", "example", "example_zh", "ipa", "book")
NUMERIC = {"id", "grade", "term", "unit_order"}


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\r", "\\r").replace("\n", "\\n").replace("\t", "\\t") + '"'


def build(source, out):
    with source.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        if not set(FIELDS).issubset(reader.fieldnames or []):
            raise ValueError("Missing required CSV fields: " + ", ".join(FIELDS))
        rows, ids = [], set()
        for row in reader:
            values = {k: row[k] or "" for k in FIELDS}
            for k in NUMERIC:
                values[k] = int(values[k])
            if values["id"] <= 0 or values["id"] in ids:
                raise ValueError("Word IDs must be positive and unique")
            if values["grade"] not in range(3, 7) or values["term"] not in (1, 2):
                raise ValueError("Grade must be 3–6 and term 1 or 2")
            if values["unit_order"] < 0 or any(not values[k].strip() for k in ("word", "meaning", "example", "example_zh", "unit", "book")):
                raise ValueError("Invalid vocabulary fields")
            if any(any(ord(c) < 32 and c not in "\r\n\t" for c in v)
                   for v in values.values() if isinstance(v, str)):
                raise ValueError("Control character in vocabulary field")
            ids.add(values["id"])
            rows.append(values)
    if not rows:
        raise ValueError("No vocabulary rows")
    rows.sort(key=lambda row: (row["grade"], row["term"], row["unit_order"], row["id"]))
    lines = ["return {"]
    for row in rows:
        lines.append("{" + ",".join(k + "=" + (str(row[k]) if k in NUMERIC else quote(row[k])) for k in FIELDS) + "},")
    lines.append("}")
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return len(rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    print(f"{build(args.csv, args.out)} vocabulary records")
