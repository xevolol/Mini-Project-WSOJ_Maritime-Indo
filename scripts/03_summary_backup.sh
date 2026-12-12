#!/usr/bin/env bash
# =====================================================
# 03_summary_backup.sh - Ringkasan statistik + arsip tar.gz
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
CSV_IN="$BASE/clean-data/$TGL/wave_warning.csv"
SUMMARY_OUT="$BASE/clean-data/$TGL/summary_$TGL.txt"
BACKUP_OUT="$BASE/backups/wave_$TGL.tar.gz"

mkdir -p "$BASE/backups"

TOTAL=$(( $(wc -l < "$CSV_IN") - 1 ))
[ "$TOTAL" -lt 0 ] && TOTAL=0

{
  echo "Tanggal : $TGL"
  echo "Sumber  : BMKG Maritim (wave-warning.json)"
  echo "Total   : $TOTAL baris data"
  echo "--- Sebaran Status ---"
  awk -F',' 'NR>1 {print $4}' "$CSV_IN" | sort | uniq -c | sort -nr
  echo "--- 5 Wilayah Terbanyak ---"
  awk -F',' 'NR>1 {print $2}' "$CSV_IN" | sort | uniq -c | sort -nr | head -n 5
} > "$SUMMARY_OUT"

tar -czf "$BACKUP_OUT" -C "$BASE" "raw-data/$TGL" "clean-data/$TGL"

echo "[OK] Ringkasan : $SUMMARY_OUT"
echo "[OK] Arsip     : $BACKUP_OUT"
