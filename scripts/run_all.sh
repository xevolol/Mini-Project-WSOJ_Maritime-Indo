#!/usr/bin/env bash
set -euo pipefail

BASE="$HOME/maritim_de"
DIR="$BASE/scripts"
TANGGAL=$(date +%F)
LOG_FILE="$BASE/logs/pipeline_$TANGGAL.log"
CSV_FILE="$BASE/clean/$TANGGAL/wave_warning.csv"

on_error() {
  echo "[ERROR] Pipeline GAGAL pada baris $1 di waktu $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
}
trap 'on_error $LINENO' ERR

{
  echo "=========================================="
  echo "[START] Pipeline dijalankan: $(date '+%Y-%m-%d %H:%M:%S')"
  "$DIR/01_fetch.sh"
  "$DIR/02_clean.sh"

  ROW_COUNT=$(wc -l < "$CSV_FILE")
  if [ "$ROW_COUNT" -le 1 ]; then
    echo "[WARN] Data Quality Check: CSV kosong. Load DB dilewati."
  else
    echo "[OK] Data Quality Check lolos ($((ROW_COUNT - 1)) baris valid)."
    "$DIR/05_load_db.sh"
  fi

  "$DIR/03_summary_backup.sh"
  "$DIR/04_cleanup.sh"
  cp "$BASE/clean/$TANGGAL/wave_warning.csv" /var/www/html/wave_warning.csv
  cp "$BASE/clean/$TANGGAL/summary_$TANGGAL.txt" /var/www/html/summary.txt
  bash "$BASE/scripts/generate_web.sh"
  echo "[DONE] Pipeline selesai: $(date '+%Y-%m-%d %H:%M:%S')"
  echo "=========================================="
} >> "$LOG_FILE" 2>&1

cat "$LOG_FILE"
