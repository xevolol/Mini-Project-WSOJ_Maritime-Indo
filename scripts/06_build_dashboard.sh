#!/usr/bin/env bash
# =====================================================
# 06_build_dashboard.sh - Tahap 4: buat dashboard HTML (tema gelap)
# Isi: status kesehatan pipeline (pipeline, backup, resource),
#      legenda 7 tingkat BMKG (dari DevOps), grafik per provinsi,
#      tren harian dari SQLite, riwayat eksekusi, unduh CSV,
#      tabel detail dengan pencarian + filter status.
# Tanpa library/CDN luar: tetap tampil walau tanpa internet.
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
LOG_DIR="/home/budi/logs"
WEB="/var/www/html/dashboard"
CLEAN="$BASE/clean-data/$TGL"
CSV="$CLEAN/wave_warning.csv"
ACCESS="$CLEAN/access_summary.csv"
DB="$BASE/db/maritim.db"
SRC=$(cat "$BASE/raw-data/$TGL/sumber.txt" 2>/dev/null || echo "-")
NOW=$(date '+%Y-%m-%d %H:%M:%S')

mkdir -p "$WEB/data"

# ---------- Salin CSV untuk diunduh (simpan 30 hari) ----------
[ -s "$CSV" ] && cp "$CSV" "$WEB/data/wave_warning_$TGL.csv"
[ -s "$ACCESS" ] && cp "$ACCESS" "$WEB/data/access_summary_$TGL.csv"
find "$WEB/data" -name '*.csv' -mtime +30 -delete 2>/dev/null || true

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

# ---------- Status kesehatan ----------
P_STATUS=$(ambil "$LOG_DIR/pipeline_status.txt" 1); [ "$P_STATUS" = "-" ] && P_STATUS="BELUM ADA"
P_WAKTU=$(ambil "$LOG_DIR/pipeline_status.txt" 2)
P_PESAN=$(ambil "$LOG_DIR/pipeline_status.txt" 3)
B_STATUS=$(ambil "$LOG_DIR/backup_status.txt" 1); [ "$B_STATUS" = "-" ] && B_STATUS="BELUM ADA"
B_WAKTU=$(ambil "$LOG_DIR/backup_status.txt" 2)
B_PESAN=$(ambil "$LOG_DIR/backup_status.txt" 3)
R_WAKTU=$(ambil "$LOG_DIR/resource_latest.txt" 1)
R_CPU=$(ambil "$LOG_DIR/resource_latest.txt" 2)
R_RAM=$(ambil "$LOG_DIR/resource_latest.txt" 3)
R_DISK=$(ambil "$LOG_DIR/resource_latest.txt" 4)
R_LOAD=$(ambil "$LOG_DIR/resource_latest.txt" 5)

# Warna kartu CPU: merah >80%, kuning >50%
CPU_KELAS="ok"
case "$R_CPU" in
  ''|*[!0-9.]*) CPU_KELAS="warn" ;;
  *) CPU_KELAS=$(awk -v c="$R_CPU" 'BEGIN { if (c > 80) print "err"; else if (c > 50) print "warn"; else print "ok" }') ;;
esac

# Status keseluruhan di header
if [ "$P_STATUS" = "BERHASIL" ] && [ "$B_STATUS" = "BERHASIL" ]; then
  OVERALL="SEMUA SISTEM NORMAL"; OVERALL_KELAS="ok"
elif [ "$P_STATUS" = "GAGAL" ]; then
  OVERALL="PIPELINE BERMASALAH"; OVERALL_KELAS="err"
else
  OVERALL="PERLU PERHATIAN"; OVERALL_KELAS="warn"
fi

TOTAL=0
[ -s "$CSV" ] && TOTAL=$(( $(wc -l < "$CSV") - 1 ))

# ---------- Legenda 7 tingkat BMKG (dari generate_web.sh DevOps) ----------
LEVELS=("tenang|Tenang|0.1 - 0.5 m|#3b82f6"
        "rendah|Rendah|0.5 - 1.25 m|#22c55e"
        "sedang|Sedang|1.25 - 2.5 m|#eab308"
        "tinggi|Tinggi|2.5 - 4.0 m|#f97316"
        "sangat tinggi|Sangat Tinggi|4.0 - 6.0 m|#ef4444"
        "ekstrem|Ekstrem|6.0 - 9.0 m|#d946ef"
        "sangat ekstrem|Sangat Ekstrem|&gt; 9.0 m|#e2e8f0")
hitung() { # hitung <kategori huruf kecil>
  if [ -s "$CSV" ]; then
    awk -F',' -v k="$1" 'NR>1 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if (l==k) c++} END {print c+0}' "$CSV"
  else echo 0; fi
}

# ---------- Grafik per provinsi (10 teratas) ----------
grafik_provinsi() {
  [ -s "$CSV" ] || { echo '<p class="muted">Belum ada data hari ini.</p>'; return; }
  awk -F',' 'NR>1 {
      r = $2; gsub(/^[ \t"]+|[ \t"]+$/, "", r); gsub(/&/, "\\&amp;", r); gsub(/</, "\\&lt;", r); gsub(/>/, "\\&gt;", r)
      l = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", l)
      tot[r]++
      if (l == "sedang") sed[r]++; else if (l == "tinggi") tgi[r]++; else if (l != "tenang" && l != "rendah") ext[r]++
    }
    END { for (r in tot) printf "%d|%d|%d|%d|%s\n", tot[r], sed[r]+0, tgi[r]+0, ext[r]+0, r }' "$CSV" \
  | sort -t'|' -k1,1nr -k5,5 | awk 'NR<=10' \
  | awk -F'|' 'NR==1 {max=$1}
      { w = (max > 0) ? $1 * 100 / max : 0
        printf "<div class=\"bar-row\"><div class=\"bar-label\" title=\"%s\">%s</div><div class=\"bar-track\"><div class=\"bar\" style=\"width:%.1f%%\">", $5, $5, w
        if ($2 > 0) printf "<span class=\"seg s-sedang\" style=\"flex:%d\" title=\"Sedang: %d\"></span>", $2, $2
        if ($3 > 0) printf "<span class=\"seg s-tinggi\" style=\"flex:%d\" title=\"Tinggi: %d\"></span>", $3, $3
        if ($4 > 0) printf "<span class=\"seg s-ekstrem\" style=\"flex:%d\" title=\"Sangat Tinggi ke atas: %d\"></span>", $4, $4
        printf "</div></div><div class=\"bar-val\">%d</div></div>\n", $1 }'
}

# ---------- Tren harian dari SQLite (14 hari terakhir) ----------
grafik_tren() {
  if ! command -v sqlite3 >/dev/null 2>&1 || [ ! -s "$DB" ]; then
    echo '<p class="muted">Database belum tersedia.</p>'; return
  fi
  local data
  data=$(sqlite3 -separator '|' "$DB" "SELECT date, COUNT(*), SUM(lower(warning_level) NOT IN ('sedang','tenang','rendah')) FROM wave_warnings GROUP BY date ORDER BY date DESC LIMIT 14;" 2>/dev/null || true)
  if [ -z "$data" ]; then echo '<p class="muted">Database masih kosong.</p>'; return; fi
  echo '<div class="trend">'
  printf '%s\n' "$data" | sort -t'|' -k1,1 | awk -F'|' '
    { d[NR] = $1; t[NR] = $2; h[NR] = $3; if ($2 > max) max = $2 }
    END {
      for (i = 1; i <= NR; i++) {
        ht = (max > 0) ? t[i] * 100 / max : 0
        hh = (t[i] > 0) ? h[i] * 100 / t[i] : 0
        printf "<div class=\"tcol\" title=\"%s: %d peringatan (%d tinggi ke atas)\"><div class=\"tval\">%d</div><div class=\"tbar-wrap\"><div class=\"tbar\" style=\"height:%.1f%%\"><div class=\"tbar-hi\" style=\"height:%.1f%%\"></div></div></div><div class=\"tlabel\">%s</div></div>\n", d[i], t[i], h[i], t[i], ht, hh, substr(d[i], 6)
      }
    }'
  echo '</div>'
}

# ---------- Riwayat eksekusi pipeline (5 terakhir, dari log) ----------
riwayat_pipeline() {
  local baris files
  files=("$LOG_DIR"/pipeline_*.log)
  if [ ! -e "${files[0]}" ]; then echo '<tr><td colspan="4" class="muted">Belum ada riwayat.</td></tr>'; return; fi
  baris=$(awk '
    /\[START\] Pipeline dijalankan:/ { s = $NF; sd = $(NF-1); n = "-" }
    /Data Quality Check lolos:/      { n = $(NF-2) }
    /\[WARN\] Data Quality Check/    { n = 0 }
    /\[DONE\] Pipeline selesai:/     { if (sd != "") print sd " " s "|" $(NF-1) " " $NF "|BERHASIL|" n; sd = "" }
    /\[ERROR\] Pipeline GAGAL/       { if (sd != "") print sd " " s "|" $(NF-1) " " $NF "|GAGAL|" n; sd = "" }
  ' "${files[@]}" | tail -n 5 | tac || true)
  if [ -z "$baris" ]; then echo '<tr><td colspan="4" class="muted">Belum ada riwayat.</td></tr>'; return; fi
  while IFS='|' read -r mulai selesai st n; do
    dur=$(( $(date -d "$selesai" +%s 2>/dev/null || echo 0) - $(date -d "$mulai" +%s 2>/dev/null || echo 0) ))
    printf '<tr><td>%s</td><td><span class="dot %s"></span>%s</td><td>%s</td><td>%s dtk</td></tr>\n' "$mulai" "$(kelas "$st")" "$st" "$n" "$dur"
  done <<< "$baris"
}

# ---------- Riwayat backup (5 terakhir, dari log) ----------
riwayat_backup() {
  local baris
  baris=$(grep -E '\] (BERHASIL|GAGAL):' "$LOG_DIR/backup.log" 2>/dev/null | tail -n 5 | tac || true)
  if [ -z "$baris" ]; then echo '<tr><td colspan="3" class="muted">Belum ada riwayat.</td></tr>'; return; fi
  printf '%s\n' "$baris" | esc | sed -E 's/^\[([^]]*)\] (BERHASIL|GAGAL): (.*)$/\1|\2|\3/' \
  | while IFS='|' read -r w st ket; do
      printf '<tr><td>%s</td><td><span class="dot %s"></span>%s</td><td>%s</td></tr>\n' "$w" "$(kelas "$st")" "$st" "$ket"
    done
}

TMP="$WEB/.index.html.tmp"
{
cat << HTML
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="120">
<title>WSOJ Maritime Indo - Dashboard</title>
<style>
  :root { --bg:#0b1120; --panel:#111827; --line:#1e293b; --text:#e2e8f0; --muted:#94a3b8; --accent:#38bdf8;
          --ok:#34d399; --err:#f87171; --warn:#fbbf24; }
  * { box-sizing: border-box; }
  body { font-family: "Segoe UI", system-ui, Arial, sans-serif; margin: 0; background: var(--bg); color: var(--text); }
  header { background: linear-gradient(135deg, #0c4a6e 0%, #0b1120 70%); border-bottom: 1px solid var(--line); padding: 22px 32px; }
  .hwrap { max-width: 1200px; margin: auto; display: flex; justify-content: space-between; align-items: center; gap: 16px; flex-wrap: wrap; }
  header h1 { margin: 0 0 4px; font-size: 24px; color: #fff; }
  header p { margin: 0; color: var(--muted); font-size: 14px; }
  .pill-status { padding: 8px 16px; border-radius: 999px; font-weight: 700; font-size: 13px; letter-spacing: .5px; border: 1px solid; }
  .pill-status.ok { color: var(--ok); background: rgba(52,211,153,.12); border-color: rgba(52,211,153,.4); }
  .pill-status.err { color: var(--err); background: rgba(248,113,113,.12); border-color: rgba(248,113,113,.4); }
  .pill-status.warn { color: var(--warn); background: rgba(251,191,36,.12); border-color: rgba(251,191,36,.4); }
  main { padding: 8px 32px 24px; max-width: 1200px; margin: auto; }
  h2 { font-size: 15px; text-transform: uppercase; letter-spacing: 1px; color: var(--accent); margin: 30px 0 12px; }
  .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); gap: 14px; }
  .two { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }
  @media (max-width: 900px) { .two { grid-template-columns: 1fr; } }
  .card { background: var(--panel); border: 1px solid var(--line); border-radius: 12px; padding: 16px 18px; }
  .card .label { font-size: 12px; color: var(--muted); text-transform: uppercase; letter-spacing: .5px; }
  .card .value { font-size: 26px; font-weight: 800; margin-top: 6px; }
  .card .small { font-size: 12px; color: var(--muted); margin-top: 6px; }
  .card.ok { border-top: 3px solid var(--ok); } .card.err { border-top: 3px solid var(--err); } .card.warn { border-top: 3px solid var(--warn); }
  .card.info { border-top: 3px solid var(--accent); }
  .ok .value, .v-ok { color: var(--ok); } .err .value, .v-err { color: var(--err); } .warn .value, .v-warn { color: var(--warn); }
  .muted { color: var(--muted); font-size: 13px; }
  .legend { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 10px; }
  .leg { background: var(--panel); border: 1px solid var(--line); border-left: 5px solid #64748b; border-radius: 10px; padding: 10px 12px; }
  .leg .t { font-size: 13px; font-weight: 700; } .leg .r { font-size: 11px; color: var(--muted); }
  .leg .n { font-size: 24px; font-weight: 800; margin-top: 4px; }
  .note { background: #0f172a; border: 1px solid var(--line); border-radius: 8px; padding: 10px 14px; font-size: 12px; color: var(--muted); margin-top: 12px; }
  code { color: var(--accent); }
  .bar-row { display: grid; grid-template-columns: 170px 1fr 36px; align-items: center; gap: 10px; margin: 7px 0; font-size: 13px; }
  .bar-label { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; color: var(--text); }
  .bar-track { background: #0f172a; border-radius: 6px; height: 16px; overflow: hidden; }
  .bar { display: flex; height: 100%; border-radius: 6px; overflow: hidden; }
  .seg { display: block; height: 100%; } .s-sedang { background: #eab308; } .s-tinggi { background: #f97316; } .s-ekstrem { background: #ef4444; }
  .bar-val { text-align: right; font-weight: 700; }
  .keys { display: flex; gap: 14px; font-size: 12px; color: var(--muted); margin-top: 10px; flex-wrap: wrap; }
  .keys i { display: inline-block; width: 10px; height: 10px; border-radius: 2px; margin-right: 5px; vertical-align: middle; }
  .trend { display: flex; align-items: flex-end; gap: 8px; height: 220px; padding-top: 8px; }
  .tcol { flex: 1; display: flex; flex-direction: column; align-items: center; height: 100%; min-width: 26px; }
  .tval { font-size: 12px; font-weight: 700; margin-bottom: 4px; }
  .tbar-wrap { flex: 1; width: 100%; display: flex; align-items: flex-end; justify-content: center; }
  .tbar { width: 70%; max-width: 44px; background: linear-gradient(180deg, #38bdf8, #0369a1); border-radius: 6px 6px 0 0; display: flex; align-items: flex-end; overflow: hidden; }
  .tbar-hi { width: 100%; background: #f97316; }
  .tlabel { font-size: 11px; color: var(--muted); margin-top: 6px; }
  table { width: 100%; border-collapse: collapse; font-size: 13px; }
  th, td { padding: 9px 10px; border-bottom: 1px solid var(--line); text-align: left; }
  th { color: var(--accent); background: #0f172a; position: sticky; top: 0; font-weight: 600; }
  tr:hover td { background: rgba(56,189,248,.05); }
  .dot { display: inline-block; width: 8px; height: 8px; border-radius: 50%; margin-right: 6px; }
  .dot.ok { background: var(--ok); } .dot.err { background: var(--err); } .dot.warn { background: var(--warn); }
  .pill { padding: 3px 10px; border-radius: 999px; font-size: 11px; font-weight: 700; white-space: nowrap; }
  .p-tenang { background: #1e3a8a; color: #93c5fd; } .p-rendah { background: #064e3b; color: #6ee7b7; }
  .p-sedang { background: #713f12; color: #fde047; } .p-tinggi { background: #7c2d12; color: #fdba74; }
  .p-sangat-tinggi { background: #7f1d1d; color: #fca5a5; } .p-ekstrem { background: #701a75; color: #f5d0fe; }
  .p-sangat-ekstrem { background: #000; color: #f8fafc; border: 1px solid #475569; } .p-lain { background: #334155; color: #cbd5e1; }
  .tools { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; margin-bottom: 10px; }
  .search { background: #0f172a; border: 1px solid #334155; color: var(--text); padding: 8px 12px; border-radius: 8px; width: 260px; }
  .fbtn { background: #0f172a; border: 1px solid #334155; color: var(--muted); padding: 7px 14px; border-radius: 999px; cursor: pointer; font-size: 12px; font-weight: 600; }
  .fbtn.on { background: var(--accent); color: #0b1120; border-color: var(--accent); }
  .table-wrap { max-height: 480px; overflow: auto; border: 1px solid var(--line); border-radius: 10px; }
  .count { color: var(--muted); font-size: 12px; margin-left: auto; }
  ul.dl { margin: 0; padding: 0; list-style: none; display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 8px 24px; }
  ul.dl li::before { content: "\2193  "; color: var(--accent); }
  a { color: var(--accent); }
  footer { text-align: center; font-size: 12px; color: #64748b; padding: 24px; border-top: 1px solid var(--line); margin-top: 30px; }
</style>
</head>
<body>
<header><div class="hwrap">
  <div>
    <h1>WSOJ Maritime Indo &middot; Dashboard Peringatan Gelombang</h1>
    <p>Sumber: BMKG Maritim &middot; Tanggal data: $TGL &middot; Diperbarui: $NOW &middot; Sumber data: $SRC</p>
  </div>
  <span class="pill-status $OVERALL_KELAS">&#9679; $OVERALL</span>
</div></header>
<main>

<h2>Status Kesehatan Pipeline</h2>
<div class="grid">
  <div class="card $(kelas "$P_STATUS")"><div class="label">Pipeline terakhir</div>
    <div class="value">$P_STATUS</div>
    <div class="small">$P_WAKTU &middot; $P_PESAN</div></div>
  <div class="card $(kelas "$B_STATUS")"><div class="label">Backup ke server cadangan</div>
    <div class="value">$B_STATUS</div>
    <div class="small">$B_WAKTU &middot; $B_PESAN</div></div>
  <div class="card $CPU_KELAS"><div class="label">CPU / RAM server</div>
    <div class="value">$R_CPU%</div>
    <div class="small">RAM $R_RAM &middot; $R_WAKTU</div></div>
  <div class="card info"><div class="label">Disk / Load</div>
    <div class="value" style="color:var(--text)">$R_DISK</div>
    <div class="small">Load $R_LOAD</div></div>
</div>

<h2>Klasifikasi Tinggi Gelombang (Standar BMKG) &middot; Total $TOTAL peringatan</h2>
<div class="legend">
HTML

for item in "${LEVELS[@]}"; do
  IFS='|' read -r key nama rentang warna <<< "$item"
  echo "  <div class=\"leg\" style=\"border-left-color:$warna\"><div class=\"t\">$nama</div><div class=\"r\">$rentang</div><div class=\"n\" style=\"color:$warna\">$(hitung "$key")</div></div>"
done

cat << HTML
</div>
<div class="note"><b>Catatan sumber data:</b> API BMKG <code>wave-warning.json</code> hanya memuat perairan berstatus peringatan dini (kategori Sedang ke atas), sehingga kategori Tenang dan Rendah biasanya bernilai 0.</div>

<div class="two">
  <div>
    <h2>Provinsi dengan Peringatan Terbanyak</h2>
    <div class="card">
HTML
grafik_provinsi
cat << HTML
      <div class="keys"><span><i style="background:#eab308"></i>Sedang</span><span><i style="background:#f97316"></i>Tinggi</span><span><i style="background:#ef4444"></i>Sangat Tinggi ke atas</span></div>
    </div>
  </div>
  <div>
    <h2>Tren Harian (Database SQLite)</h2>
    <div class="card">
HTML
grafik_tren
cat << HTML
      <div class="keys"><span><i style="background:#38bdf8"></i>Total peringatan per hari</span><span><i style="background:#f97316"></i>Porsi Tinggi ke atas</span></div>
    </div>
  </div>
</div>

<div class="two">
  <div>
    <h2>Riwayat Eksekusi Pipeline</h2>
    <div class="card" style="padding:0"><table>
      <tr><th>Mulai</th><th>Status</th><th>Baris</th><th>Durasi</th></tr>
HTML
riwayat_pipeline
cat << HTML
    </table></div>
  </div>
  <div>
    <h2>Riwayat Backup (rsync via SSH)</h2>
    <div class="card" style="padding:0"><table>
      <tr><th>Waktu</th><th>Status</th><th>Keterangan</th></tr>
HTML
riwayat_backup
cat << HTML
    </table></div>
  </div>
</div>

<h2>Unduh Dataset Bersih (CSV)</h2>
<div class="card"><ul class="dl">
HTML

ls -1r "$WEB/data/"*.csv 2>/dev/null | awk 'NR<=14' | while read -r f; do
  n=$(basename "$f" | esc)
  echo "  <li><a href=\"data/$n\" download>$n</a></li>"
done || true

cat << HTML
</ul></div>

<h2>Detail Peringatan ($TGL)</h2>
<div class="tools">
  <input class="search" id="q" placeholder="Cari provinsi / perairan / kode..." oninput="terapkan()">
  <button class="fbtn on" data-f="semua" onclick="pilih(this)">Semua</button>
  <button class="fbtn" data-f="sedang" onclick="pilih(this)">Sedang</button>
  <button class="fbtn" data-f="tinggi" onclick="pilih(this)">Tinggi</button>
  <button class="fbtn" data-f="ekstrem" onclick="pilih(this)">Sangat Tinggi ke atas</button>
  <span class="count" id="jml"></span>
</div>
<div class="table-wrap"><table id="t">
<thead><tr><th>No</th><th>Provinsi</th><th>Perairan</th><th>Status</th><th>Kode</th></tr></thead>
<tbody>
HTML

if [ -s "$CSV" ]; then
  awk -F',' 'NR>1 {
    for (i = 1; i <= NF; i++) { gsub(/&/, "\\&amp;", $i); gsub(/</, "\\&lt;", $i); gsub(/>/, "\\&gt;", $i); gsub(/"/, "", $i) }
    l = tolower($4); gsub(/^[ \t]+|[ \t]+$/, "", l)
    cls = "p-lain"; grp = "lain"
    if (l=="tenang"||l=="rendah"||l=="sedang"||l=="tinggi"||l=="sangat tinggi"||l=="ekstrem"||l=="sangat ekstrem") { cls = "p-" l; gsub(/ /, "-", cls) }
    if (l=="sedang") grp = "sedang"; else if (l=="tinggi") grp = "tinggi"; else if (l=="sangat tinggi"||l=="ekstrem"||l=="sangat ekstrem") grp = "ekstrem"
    printf "<tr data-g=\"%s\"><td>%d</td><td>%s</td><td>%s</td><td><span class=\"pill %s\">%s</span></td><td>%s</td></tr>\n", grp, NR-1, $2, $3, cls, toupper(l), $5
  }' "$CSV"
fi

cat << HTML
</tbody>
</table></div>
<script>
var filter = "semua";
function pilih(b) {
  document.querySelectorAll(".fbtn").forEach(function (x) { x.classList.remove("on"); });
  b.classList.add("on"); filter = b.getAttribute("data-f"); terapkan();
}
function terapkan() {
  var v = document.getElementById("q").value.toLowerCase(), n = 0;
  document.querySelectorAll("#t tbody tr").forEach(function (r) {
    var cocok = (filter === "semua" || r.getAttribute("data-g") === filter) && r.textContent.toLowerCase().indexOf(v) > -1;
    r.style.display = cocok ? "" : "none"; if (cocok) n++;
  });
  document.getElementById("jml").textContent = "Menampilkan " + n + " baris";
}
terapkan();
</script>
</main>
<footer>Mini Project Workshop Sistem Operasi dan Jaringan &middot; Halaman ini dibuat otomatis oleh 06_build_dashboard.sh (Bash) &middot; Self-hosted di Apache</footer>
</body>
</html>
HTML
} > "$TMP"

mv "$TMP" "$WEB/index.html"
echo "[OK] Dashboard diperbarui: $WEB/index.html ($TOTAL baris)"
