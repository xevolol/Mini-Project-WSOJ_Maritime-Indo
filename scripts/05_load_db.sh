#!/usr/bin/env bash
# =====================================================
# 05_load_db.sh - Simpan CSV bersih ke SQLite
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
CSV_IN="$BASE/clean-data/$TGL/wave_warning.csv"
DB_DIR="$BASE/db"
DB_FILE="$DB_DIR/maritim.db"

mkdir -p "$DB_DIR"

if [ ! -s "$CSV_IN" ] || [ "$(wc -l < "$CSV_IN")" -le 1 ]; then
  echo "[SKIP] CSV kosong untuk $TGL, load DB dilewati"
  exit 0
fi

sqlite3 "$DB_FILE" << SQL
CREATE TABLE IF NOT EXISTS wave_warnings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  date TEXT,
  region TEXT,
  area TEXT,
  warning_level TEXT,
  code TEXT,
  loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
DELETE FROM wave_warnings WHERE date = '$TGL';
DROP TABLE IF EXISTS temp_import;
.mode csv
.import "$CSV_IN" temp_import
INSERT INTO wave_warnings (date, region, area, warning_level, code)
  SELECT Date, Region, Area, Warning_Level, Code FROM temp_import;
DROP TABLE temp_import;
SQL

JUMLAH=$(sqlite3 "$DB_FILE" "SELECT COUNT(*) FROM wave_warnings WHERE date = '$TGL';")
echo "[OK] Load SQLite: $JUMLAH baris untuk $TGL -> $DB_FILE"
