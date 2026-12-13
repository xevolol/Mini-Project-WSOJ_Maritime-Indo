#!/usr/bin/env bash
# =====================================================
# 02_clean.sh - Tahap 2: bersihkan data mentah jadi CSV
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
RAW_DIR="$BASE/raw-data/$TGL"
RAW_JSON="$RAW_DIR/wave-warning.json"
RAW_ACCESS="$RAW_DIR/access.log"
CLEAN_DIR="$BASE/clean-data/$TGL"
CSV_OUT="$CLEAN_DIR/wave_warning.csv"
ACCESS_CSV="$CLEAN_DIR/access_summary.csv"

mkdir -p "$CLEAN_DIR"

# ---------- 1. JSON BMKG -> CSV ----------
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
                    rows.append([tgl, str(reg_name).replace(",", ";"), area, str(level), code])

with open(csv_path, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["Date", "Region", "Area", "Warning_Level", "Code"])
    w.writerows(rows)

print(f"[OK] Jumlah baris data gelombang: {len(rows)}")
PY
echo "[OK] CSV gelombang tersimpan: $CSV_OUT"

# ---------- 2. Access log -> ringkasan per IP (awk | sort | uniq) ----------
{
  echo "IP,Jumlah_Request"
  if [ -s "$RAW_ACCESS" ]; then
    awk '{print $1}' "$RAW_ACCESS" | sort | uniq -c | sort -nr | awk '{print $2 "," $1}'
  fi
} > "$ACCESS_CSV"
echo "[OK] Ringkasan access log tersimpan: $ACCESS_CSV"
