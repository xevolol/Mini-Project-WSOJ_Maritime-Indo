#!/usr/bin/env bash
set -euo pipefail

TGL=$(date +%F)
BASE="$HOME/maritim_de"
CSV_IN="$BASE/clean/$TGL/wave_warning.csv"
SUMMARY_OUT="$BASE/clean/$TGL/summary_$TGL.txt"
BACKUP_OUT="$BASE/backup/wave_$TGL.tar.gz"

TOTAL_BARIS=$(($(wc -l < "$CSV_IN") - 1))

{
  echo "Tanggal : $TGL"
  echo "Total   : $TOTAL_BARIS baris data"
  echo "--- Status ---"
  awk -F',' 'NR>1 {print $4}' "$CSV_IN" | sort | uniq -c | sort -nr
} > "$SUMMARY_OUT"

tar -czf "$BACKUP_OUT" -C "$BASE" "raw/$TGL" "clean/$TGL"
echo "[OK] Ringkasan : $SUMMARY_OUT"
echo "[OK] Backup    : $BACKUP_OUT"
