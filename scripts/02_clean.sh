#!/usr/bin/env bash
set -euo pipefail

TGL=$(date +%F)
RAW_JSON="$HOME/maritim_de/raw/$TGL/wave-warning.json"
CLEAN_DIR="$HOME/maritim_de/clean/$TGL"
CSV_OUT="$CLEAN_DIR/wave_warning.csv"

mkdir -p "$CLEAN_DIR"

python3 - "$RAW_JSON" "$CSV_OUT" "$TGL" << 'PY'
import csv, json, sys

raw_path, csv_path, tgl = sys.argv[1], sys.argv[2], sys.argv[3]
with open(raw_path, "r", encoding="utf-8") as f:
    data = json.load(f)

rows = []
regions = data.get("regions", {})
if isinstance(regions, dict):
    for reg_name, reg_val in regions.items():
        if not isinstance(reg_val, dict):
            continue
        warn = reg_val.get("warning", {})
        if not isinstance(warn, dict):
            continue
        for level, items in warn.items():
            if not isinstance(items, list):
                continue
            for item in items:
                if isinstance(item, dict):
                    area = str(item.get("id") or item.get("en") or "N/A").replace(",", ";")
                    code = str(item.get("code") or "N/A").replace(",", ";")
                    rows.append([tgl, str(reg_name), area, str(level), code])

with open(csv_path, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["Date", "Region", "Area", "Warning_Level", "Code"])
    w.writerows(rows)

print(f"[OK] Jumlah baris data: {len(rows)}")
PY

echo "[OK] CSV tersimpan: $CSV_OUT"
