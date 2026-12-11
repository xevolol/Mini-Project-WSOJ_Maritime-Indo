#!/usr/bin/env bash
set -euo pipefail

TANGGAL=$(date +%F)
BASE="$HOME/maritim_de"
CSV_IN="$BASE/clean/$TANGGAL/wave_warning.csv"
DB_DIR="$BASE/db"
DB_FILE="$DB_DIR/maritim.db"

mkdir -p "$DB_DIR"

if [ ! -s "$CSV_IN" ] || [ "$(wc -l < "$CSV_IN")" -le 1 ]; then
  echo "[SKIP] CSV kosong atau tidak ada data baru untuk tanggal $TANGGAL. Load DB dilewati."
  exit 0
fi

sqlite3 "$DB_FILE" << 'SQL'
CREATE TABLE IF NOT EXISTS wave_warnings (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    date TEXT,
    area TEXT,
    warning_level TEXT,
    wave_height TEXT,
    valid_until TEXT,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
SQL

sqlite3 "$DB_FILE" "DELETE FROM wave_warnings WHERE date = '$TANGGAL';"

# Hapus baris header secara eksplisit lalu import semua baris data
tail -n +2 "$CSV_IN" > "/tmp/wave_clean_$TANGGAL.csv"

sqlite3 "$DB_FILE" << SQL
.mode csv
.import "/tmp/wave_clean_$TANGGAL.csv" temp_import
INSERT INTO wave_warnings (date, area, warning_level, wave_height, valid_until)
SELECT * FROM temp_import;
DROP TABLE temp_import;
SQL

rm -f "/tmp/wave_clean_$TANGGAL.csv"
echo "[OK] Load ke SQLite selesai: $DB_FILE"
