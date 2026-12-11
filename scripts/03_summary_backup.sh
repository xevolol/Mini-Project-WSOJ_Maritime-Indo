#!/usr/bin/env bash
set -euo pipefail

TANGGAL=$(date +%F)
BASE="$HOME/maritim_de"
CSV_IN="$BASE/clean/$TANGGAL/wave_warning.csv"
SUMMARY_OUT="$BASE/clean/$TANGGAL/summary_$TANGGAL.txt"
BACKUP_OUT="$BASE/backup/wave_$TANGGAL.tar.gz"

TOTAL_ROWS=$(($(wc -l < "$CSV_IN") - 1))
[ "$TOTAL_ROWS" -lt 0 ] && TOTAL_ROWS=0

{
  echo "Tanggal : $TANGGAL"
  echo "Sumber  : BMKG Maritim (wave-warning.json)"
  echo "Total   : $TOTAL_ROWS baris data"
  echo "--- Sebaran Status ---"
  if [ "$TOTAL_ROWS" -gt 0 ]; then
    awk -F',' 'NR>1 {gsub(/^"|"$/, "", $3); print $3}' "$CSV_IN" | sort | uniq -c | sort -nr
  else
    echo "Belum ada baris data terdeteksi"
  fi
} > "$SUMMARY_OUT"

tar -czf "$BACKUP_OUT" -C "$BASE" "raw/$TANGGAL" "clean/$TANGGAL"

echo "[OK] Ringkasan : $SUMMARY_OUT"
echo "[OK] Backup    : $BACKUP_OUT"
