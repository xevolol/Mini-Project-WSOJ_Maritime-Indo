#!/usr/bin/env bash
set -e

BASE="$HOME/maritim_de"
WEB_DIR="/var/www/html"
TANGGAL=$(date +%Y-%m-%d)
WAKTU=$(date '+%Y-%m-%d %H:%M:%S WIB')

CSV_SRC="$BASE/clean/$TANGGAL/wave_warning.csv"
SUM_SRC="$BASE/clean/$TANGGAL/summary_$TANGGAL.txt"

if [ -f "$CSV_SRC" ]; then
  cp "$CSV_SRC" "$WEB_DIR/wave_warning.csv"
  STATUS="HEALTHY (Data tanggal $TANGGAL tersedia)"
else
  STATUS="ACTIVE (Menunggu eksekusi data tanggal $TANGGAL)"
fi

SUMMARY_CONTENT="Belum ada ringkasan statistik untuk tanggal $TANGGAL."
[ -f "$SUM_SRC" ] && SUMMARY_CONTENT=$(cat "$SUM_SRC")

cat << HTML > "$WEB_DIR/index.html"
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8">
  <title>WSOJ Maritime Indo - Data Portal</title>
  <style>
    body { font-family: Arial, sans-serif; background: #0f172a; color: #f1f5f9; margin: 0; padding: 30px; }
    .box { max-width: 850px; margin: auto; background: #1e293b; padding: 24px; border-radius: 10px; border: 1px solid #334155; }
    h1 { color: #38bdf8; margin-top: 0; }
    .status { background: #064e3b; color: #6ee7b7; padding: 10px 14px; border-radius: 6px; font-weight: bold; margin-bottom: 20px; }
    pre { background: #0f172a; padding: 15px; border-radius: 6px; overflow-x: auto; color: #cbd5e1; }
    .btn { display: inline-block; background: #0284c7; color: #fff; text-decoration: none; padding: 10px 18px; border-radius: 6px; font-weight: bold; margin-top: 10px; }
    .btn:hover { background: #0369a1; }
    footer { margin-top: 20px; font-size: 0.85em; color: #94a3b8; }
  </style>
</head>
<body>
  <div class="box">
    <h1>WSOJ Maritime Indo - Live Monitoring</h1>
    <div class="status">Status Kesehatan Pipeline: $STATUS</div>
    <h3>Ringkasan Data Terbaru</h3>
    <pre>$SUMMARY_CONTENT</pre>
    <h3>Dataset Bersih</h3>
    <a class="btn" href="wave_warning.csv" download>Unduh Dataset Bersih (wave_warning.csv)</a>
    <footer>Terakhir diperbarui oleh Bash Pipeline: $WAKTU</footer>
  </div>
</body>
</html>
HTML

echo "[WEB] Dashboard statis berhasil di-generate ke $WEB_DIR/index.html"
