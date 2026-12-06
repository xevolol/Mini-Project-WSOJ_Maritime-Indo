#!/bin/bash
# =====================================================
# log_resource.sh - Catat penggunaan resource server
# Alat           : top, free, df, ps
# Dijalankan oleh: user budi (otomatis lewat cron)
# Pemilik script : SysAdmin
# =====================================================

LOG_DIR="/home/budi/logs"
LOG_FILE="$LOG_DIR/resource.log"
LATEST_FILE="$LOG_DIR/resource_latest.txt"

mkdir -p "$LOG_DIR"
WAKTU=$(date '+%Y-%m-%d %H:%M:%S')

# CPU terpakai (%) = 100 - idle. Diambil sampel ke-2 dari top supaya akurat
CPU=$(top -bn2 -d1 | awk '/Cpu\(s\)/ {v = 100 - $8} END {printf "%.1f", v}')

# RAM terpakai (MB dan persen)
RAM=$(free -m | awk '/^Mem:/ {printf "%d/%d MB (%.1f%%)", $3, $2, $3*100/$2}')

# Disk partisi utama /
DISK=$(df -h / | awk 'NR==2 {print $3 "/" $2 " (" $5 ")"}')

# Beban rata-rata 1, 5, 15 menit terakhir
LOAD=$(cut -d ' ' -f 1-3 /proc/loadavg)

# Ringkasan satu baris
echo "[$WAKTU] CPU=${CPU}% | RAM=$RAM | DISK=$DISK | LOAD=$LOAD" >> "$LOG_FILE"

# 5 proses yang paling banyak memakai RAM
echo "  Top 5 proses (RAM):" >> "$LOG_FILE"
ps -eo pid,user,%cpu,%mem,comm --sort=-%mem | head -n 6 | sed 's/^/    /' >> "$LOG_FILE"

# File ringkas untuk dashboard (selalu ditimpa dengan data terbaru)
echo "$WAKTU|$CPU|$RAM|$DISK|$LOAD" > "$LATEST_FILE"