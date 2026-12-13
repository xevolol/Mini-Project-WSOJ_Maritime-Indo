#!/usr/bin/env bash
umask 027
# =====================================================
# run_all.sh - Script utama pipeline (dijalankan cron sebagai budi)
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
DIR="$BASE/scripts"
LOG_DIR="/home/budi/logs"
TGL=$(date +%F)
LOG_FILE="$LOG_DIR/pipeline_$TGL.log"
STATUS_FILE="$LOG_DIR/pipeline_status.txt"
CSV_FILE="$BASE/clean-data/$TGL/wave_warning.csv"

mkdir -p "$LOG_DIR"
waktu() { date '+%Y-%m-%d %H:%M:%S'; }

gagal() {
  echo "[ERROR] Pipeline GAGAL di baris $1 pada $(waktu)" >> "$LOG_FILE"
  echo "GAGAL|$(waktu)|cek $LOG_FILE" > "$STATUS_FILE"
  "$DIR/06_build_dashboard.sh" >> "$LOG_FILE" 2>&1 || true
}
trap 'gagal $LINENO' ERR

{
  echo "=========================================="
  echo "[START] Pipeline dijalankan: $(waktu)"
  "$DIR/01_fetch.sh"
  "$DIR/02_clean.sh"

  BARIS=$(( $(wc -l < "$CSV_FILE") - 1 ))
  if [ "$BARIS" -le 0 ]; then
    echo "[WARN] Data Quality Check: CSV kosong, load DB dilewati"
  else
    echo "[OK] Data Quality Check lolos: $BARIS baris valid"
    "$DIR/05_load_db.sh"
  fi

  "$DIR/03_summary_backup.sh"
  "$DIR/04_cleanup.sh"

  echo "BERHASIL|$(waktu)|$BARIS baris data" > "$STATUS_FILE"
  "$DIR/06_build_dashboard.sh"
  echo "[DONE] Pipeline selesai: $(waktu)"
  echo "=========================================="
} >> "$LOG_FILE" 2>&1
