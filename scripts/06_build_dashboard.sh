#!/usr/bin/env bash
# =====================================================
# 06_build_dashboard.sh - Tahap 4: buat dashboard HTML
# Isi: ringkasan data terbaru, legenda 7 tingkat BMKG (dari DevOps), link unduh CSV,
#      status kesehatan pipeline (pipeline, backup, resource)
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
LOG_DIR="/home/budi/logs"
WEB="/var/www/html/dashboard"
CLEAN="$BASE/clean-data/$TGL"
CSV="$CLEAN/wave_warning.csv"
ACCESS="$CLEAN/access_summary.csv"
SRC=$(cat "$BASE/raw-data/$TGL/sumber.txt" 2>/dev/null || echo "-")
NOW=$(date '+%Y-%m-%d %H:%M:%S')

mkdir -p "$WEB/data"

# ---------- Salin CSV untuk diunduh ----------
[ -s "$CSV" ] && cp "$CSV" "$WEB/data/wave_warning_$TGL.csv"
[ -s "$ACCESS" ] && cp "$ACCESS" "$WEB/data/access_summary_$TGL.csv"

# ---------- Fungsi bantu ----------
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
ambil() { # ambil <file> <kolom>  (pemisah |)
  if [ -s "$1" ]; then cut -d'|' -f"$2" "$1" | head -n 1 | esc; else echo "-"; fi
}
kelas() {
  case "$1" in
    BERHASIL) echo "ok" ;;
    GAGAL)    echo "err" ;;
    *)        echo "warn" ;;
  esac
}

P_STATUS=$(ambil "$LOG_DIR/pipeline_status.txt" 1); [ "$P_STATUS" = "-" ] && P_STATUS="BELUM ADA"
P_WAKTU=$(ambil "$LOG_DIR/pipeline_status.txt" 2)
P_PESAN=$(ambil "$LOG_DIR/pipeline_status.txt" 3)
B_STATUS=$(ambil "$LOG_DIR/backup_status.txt" 1); [ "$B_STATUS" = "-" ] && B_STATUS="BELUM ADA"
B_WAKTU=$(ambil "$LOG_DIR/backup_status.txt" 2)
R_WAKTU=$(ambil "$LOG_DIR/resource_latest.txt" 1)
R_CPU=$(ambil "$LOG_DIR/resource_latest.txt" 2)
R_RAM=$(ambil "$LOG_DIR/resource_latest.txt" 3)
R_DISK=$(ambil "$LOG_DIR/resource_latest.txt" 4)
R_LOAD=$(ambil "$LOG_DIR/resource_latest.txt" 5)

TOTAL=0
[ -s "$CSV" ] && TOTAL=$(( $(wc -l < "$CSV") - 1 ))

# ---------- Hitung jumlah per kategori BMKG (7 tingkat) ----------
LEVELS=("tenang|Tenang|0.1 - 0.5 m|#3b82f6"
        "rendah|Rendah|0.5 - 1.25 m|#22c55e"
        "sedang|Sedang|1.25 - 2.5 m|#eab308"
        "tinggi|Tinggi|2.5 - 4.0 m|#f97316"
        "sangat tinggi|Sangat Tinggi|4.0 - 6.0 m|#ef4444"
        "ekstrem|Ekstrem|6.0 - 9.0 m|#d946ef"
        "sangat ekstrem|Sangat Ekstrem|&gt; 9.0 m|#111827")
hitung() { # hitung <kategori huruf kecil>
  if [ -s "$CSV" ]; then
    awk -F',' -v k="$1" 'NR>1 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if (l==k) c++} END {print c+0}' "$CSV"
  else echo 0; fi
}

TMP="$WEB/.index.html.tmp"
{
cat << HTML
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="60">
<title>WSOJ Maritime Indo - Dashboard</title>
<style>
  body { font-family: Arial, sans-serif; margin: 0; background: #f2f5f9; color: #1f2933; }
  header { background: #0b3d6b; color: #fff; padding: 20px 32px; }
  header h1 { margin: 0 0 4px; font-size: 24px; }
  header p { margin: 0; opacity: .85; }
  main { padding: 24px 32px; max-width: 1100px; margin: auto; }
  h2 { font-size: 18px; margin: 28px 0 12px; }
  .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); gap: 16px; }
  .card { background: #fff; border-radius: 8px; padding: 16px; box-shadow: 0 1px 3px rgba(0,0,0,.08); }
  .card .label { font-size: 13px; color: #52606d; }
  .card .value { font-size: 22px; font-weight: bold; margin-top: 6px; }
  .card .small { font-size: 12px; color: #7b8794; margin-top: 6px; }
  .ok { color: #1a7f37; } .err { color: #c62828; } .warn { color: #b26a00; }
  table { width: 100%; border-collapse: collapse; background: #fff; font-size: 14px; }
  th, td { padding: 8px 10px; border-bottom: 1px solid #e4e7eb; text-align: left; }
  th { background: #e9eef4; }
  .legend { display: grid; grid-template-columns: repeat(auto-fit, minmax(135px, 1fr)); gap: 10px; }
  .leg { background: #fff; border-radius: 8px; padding: 10px 12px; border-left: 5px solid #64748b; box-shadow: 0 1px 3px rgba(0,0,0,.08); }
  .leg .t { font-size: 13px; font-weight: bold; } .leg .r { font-size: 11px; color: #7b8794; }
  .leg .n { font-size: 22px; font-weight: bold; margin-top: 4px; }
  .note { background: #e9eef4; border-radius: 8px; padding: 10px 14px; font-size: 12px; color: #52606d; margin-top: 12px; }
  .pill { padding: 2px 9px; border-radius: 999px; font-size: 12px; font-weight: bold; white-space: nowrap; }
  .p-tenang { background: #dbeafe; color: #1e40af; } .p-rendah { background: #dcfce7; color: #166534; }
  .p-sedang { background: #fef9c3; color: #854d0e; } .p-tinggi { background: #ffedd5; color: #9a3412; }
  .p-sangat-tinggi { background: #fee2e2; color: #991b1b; } .p-ekstrem { background: #fae8ff; color: #86198f; }
  .p-sangat-ekstrem { background: #111827; color: #f9fafb; } .p-lain { background: #e5e7eb; color: #374151; }
  .search { padding: 7px 10px; border: 1px solid #cbd2d9; border-radius: 6px; width: 260px; margin-bottom: 10px; }
  a { color: #0b5cad; }
  footer { text-align: center; font-size: 12px; color: #7b8794; padding: 20px; }
</style>
</head>
<body>
<header>
  <h1>WSOJ Maritime Indo - Dashboard Peringatan Gelombang</h1>
  <p>Data: BMKG Maritim &middot; Tanggal data: $TGL &middot; Diperbarui: $NOW</p>
</header>
<main>

<h2>Status Kesehatan Pipeline</h2>
<div class="grid">
  <div class="card"><div class="label">Pipeline terakhir</div>
    <div class="value $(kelas "$P_STATUS")">$P_STATUS</div>
    <div class="small">$P_WAKTU &middot; $P_PESAN</div></div>
  <div class="card"><div class="label">Backup ke server cadangan</div>
    <div class="value $(kelas "$B_STATUS")">$B_STATUS</div>
    <div class="small">$B_WAKTU</div></div>
  <div class="card"><div class="label">CPU / RAM server</div>
    <div class="value">$R_CPU%</div>
    <div class="small">RAM $R_RAM &middot; $R_WAKTU</div></div>
  <div class="card"><div class="label">Disk / Load</div>
    <div class="value">$R_DISK</div>
    <div class="small">Load $R_LOAD</div></div>
</div>

<h2>Ringkasan Data Terbaru</h2>
<div class="grid">
  <div class="card"><div class="label">Total peringatan</div><div class="value">$TOTAL</div>
    <div class="small">Sumber data: $SRC</div></div>
HTML

cat << HTML
</div>

<h2>Klasifikasi Tinggi Gelombang (Standar BMKG)</h2>
<div class="legend">
HTML

for item in "${LEVELS[@]}"; do
  IFS='|' read -r key nama rentang warna <<< "$item"
  echo "  <div class=\"leg\" style=\"border-left-color:$warna\"><div class=\"t\">$nama</div><div class=\"r\">$rentang</div><div class=\"n\">$(hitung "$key")</div></div>"
done

cat << HTML
</div>
<div class="note"><b>Catatan sumber data:</b> API BMKG <code>wave-warning.json</code> hanya memuat perairan yang berstatus peringatan dini (kategori Sedang ke atas), sehingga kategori Tenang dan Rendah biasanya bernilai 0.</div>

<h2>Unduh Dataset Bersih (CSV)</h2>
<ul>
HTML

ls -1r "$WEB/data/"*.csv 2>/dev/null | head -n 14 | while read -r f; do
  n=$(basename "$f" | esc)
  echo "  <li><a href=\"data/$n\" download>$n</a></li>"
done

cat << HTML
</ul>

<h2>Detail Peringatan ($TGL)</h2>
<input class="search" id="q" placeholder="Cari wilayah / sedang / tinggi..." onkeyup="cari()">
<table id="t">
<tr><th>No</th><th>Wilayah</th><th>Perairan</th><th>Status</th><th>Kode</th></tr>
HTML

if [ -s "$CSV" ]; then
  awk -F',' 'NR>1 {
    for (i = 1; i <= NF; i++) { gsub(/&/, "\\&amp;", $i); gsub(/</, "\\&lt;", $i); gsub(/>/, "\\&gt;", $i); gsub(/"/, "", $i) }
    l = tolower($4); gsub(/^[ \t]+|[ \t]+$/, "", l)
    cls = "p-lain"
    if (l=="tenang"||l=="rendah"||l=="sedang"||l=="tinggi"||l=="sangat tinggi"||l=="ekstrem"||l=="sangat ekstrem") { cls = "p-" l; gsub(/ /, "-", cls) }
    printf "<tr><td>%d</td><td>%s</td><td>%s</td><td><span class=\"pill %s\">%s</span></td><td>%s</td></tr>\n", NR-1, $2, $3, cls, toupper(l), $5
  }' "$CSV"
fi

cat << HTML
</table>
<script>
function cari() {
  var v = document.getElementById("q").value.toLowerCase();
  document.querySelectorAll("#t tr").forEach(function (r, i) {
    if (i > 0) r.style.display = r.textContent.toLowerCase().indexOf(v) > -1 ? "" : "none";
  });
}
</script>
</main>
<footer>Mini Project Workshop Sistem Operasi dan Jaringan &middot; Halaman ini dibuat otomatis oleh 06_build_dashboard.sh</footer>
</body>
</html>
HTML
} > "$TMP"

mv "$TMP" "$WEB/index.html"
echo "[OK] Dashboard diperbarui: $WEB/index.html ($TOTAL baris)"
