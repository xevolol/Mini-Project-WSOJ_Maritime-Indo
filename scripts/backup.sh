#!/bin/bash
# =====================================================
# backup.sh - Backup data bersih ke VM backup
# Metode         : rsync via SSH key-based authentication
# Dijalankan oleh: user budi (otomatis lewat cron)
# Pemilik script : SysAdmin
# =====================================================

# ---------- PENGATURAN ----------
PROJECT_DIR="/home/budi/datapipeline"
SUMBER="$PROJECT_DIR/clean-data/"
SERVER_BACKUP="backupuser@backupsrv"
TUJUAN="/home/backupuser/backup_data/clean-data/"
LOG_DIR="/home/budi/logs"
LOG_FILE="$LOG_DIR/backup.log"
STATUS_FILE="$LOG_DIR/backup_status.txt"

# ---------- PERSIAPAN ----------
mkdir -p "$LOG_DIR"
waktu() { date '+%Y-%m-%d %H:%M:%S'; }

echo "[$(waktu)] MULAI backup $SUMBER -> $SERVER_BACKUP:$TUJUAN" >> "$LOG_FILE"

# ---------- 1. Cek folder sumber ----------
if [ ! -d "$SUMBER" ]; then
    echo "[$(waktu)] GAGAL: folder sumber tidak ada" >> "$LOG_FILE"
    echo "GAGAL|$(waktu)|folder sumber tidak ada" > "$STATUS_FILE"
    exit 1
fi

# ---------- 2. Cek koneksi ke server backup ----------
if ! ssh -o BatchMode=yes -o ConnectTimeout=10 "$SERVER_BACKUP" true 2>> "$LOG_FILE"; then
    echo "[$(waktu)] GAGAL: server backup tidak bisa dihubungi" >> "$LOG_FILE"
    echo "GAGAL|$(waktu)|server backup tidak terjangkau" > "$STATUS_FILE"
    exit 1
fi

# ---------- 3. Kirim data dengan rsync ----------
rsync -az --mkpath --stats "$SUMBER" "$SERVER_BACKUP:$TUJUAN" >> "$LOG_FILE" 2>&1
KODE=$?

if [ $KODE -eq 0 ]; then
    echo "[$(waktu)] BERHASIL: backup selesai" >> "$LOG_FILE"
    echo "BERHASIL|$(waktu)|backup selesai" > "$STATUS_FILE"
else
    echo "[$(waktu)] GAGAL: rsync error (kode $KODE)" >> "$LOG_FILE"
    echo "GAGAL|$(waktu)|rsync error kode $KODE" > "$STATUS_FILE"
    exit 1
fi

exit 0