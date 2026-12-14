#!/usr/bin/env bash
# 04_dashboard.sh : membuat dashboard statis (HTML + CSS) dari hasil pipeline.
# Desain: DevOps (xevolol). Disesuaikan SysAdmin dengan path & file status server.
# Dipanggil di akhir run_all.sh (juga saat pipeline GAGAL).
set -euo pipefail
export LC_ALL=C

BASE="${BASE:-/home/budi/datapipeline}"
LOG_DIR="${LOG_DIR:-/home/budi/logs}"
TGL="${TGL:-$(date +%F)}"
WEB="${WEB:-/var/www/html}"
OUT_DIR="$WEB/dashboard"
CSV="$BASE/clean-data/$TGL/wave_warning.csv"
SUMMARY="$BASE/clean-data/$TGL/summary_$TGL.txt"
BACKUP="$BASE/backups/wave_$TGL.tar.gz"
PIPE_LOG="$LOG_DIR/pipeline_$TGL.log"
RSYNC_LOG="$LOG_DIR/backup.log"
RES_LOG="$LOG_DIR/resource.log"
P_STATUS_FILE="$LOG_DIR/pipeline_status.txt"
B_STATUS_FILE="$LOG_DIR/backup_status.txt"
SRC_FILE="$BASE/raw-data/$TGL/sumber.txt"
ACCESS_LOG="/var/log/apache2/access.log"
API_HOST="dataweb.bmkg.go.id"

esc(){ sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
logbox(){ if [ -r "$1" ]; then tail -n 5 "$1" | esc; else echo "(belum ada: $1)" | esc; fi; }
# ambil <file> <kolom> dari file status berformat STATUS|WAKTU|PESAN
ambil(){ if [ -s "$1" ]; then cut -d'|' -f"$2" "$1" | head -n 1 | esc; else echo ""; fi; }
kelas(){ [ "$1" = "BERHASIL" ] && echo ok || echo bad; }

mkdir -p "$OUT_DIR"
CSV_USE="$CSV"; [ -s "$CSV" ] || CSV_USE=/dev/null

# ---- 1. Cek jaringan (nc, lalu ping) ----
if command -v nc >/dev/null 2>&1 && nc -z -w 3 "$API_HOST" 443 >/dev/null 2>&1; then
  NET="TERHUBUNG"; NET_CL="ok"; NET_D="nc $API_HOST:443 berhasil"
elif ping -c 1 -W 3 "$API_HOST" >/dev/null 2>&1; then
  NET="TERHUBUNG"; NET_CL="ok"; NET_D="ping $API_HOST berhasil"
else
  NET="TERPUTUS"; NET_CL="bad"; NET_D="nc/ping ke $API_HOST gagal"
fi

# ---- 2. Status pipeline (dari pipeline_status.txt) dan sumber data ----
ROWS=0
[ -s "$CSV" ] && ROWS=$(( $(wc -l < "$CSV") - 1 ))
P_ST=$(ambil "$P_STATUS_FILE" 1); P_ST=${P_ST:-BELUM ADA}; P_CL=$(kelas "$P_ST")
P_D="$(ambil "$P_STATUS_FILE" 2), $(ambil "$P_STATUS_FILE" 3)"
SRC="-"; [ -s "$SRC_FILE" ] && SRC=$(head -n 1 "$SRC_FILE" | esc)

# ---- 3. Status backup ke server cadangan (dari backup_status.txt) + arsip lokal ----
B_ST=$(ambil "$B_STATUS_FILE" 1); B_ST=${B_ST:-BELUM ADA}; B_CL=$(kelas "$B_ST")
B_D="$(ambil "$B_STATUS_FILE" 2)"
if [ -s "$BACKUP" ]; then B_D="$B_D; arsip lokal $(du -h "$BACKUP" | awk '{print $1}')"; fi

# ---- 4. Resource server (dari log_resource.sh; cadangan: baca langsung) ----
if [ -s "$LOG_DIR/resource_latest.txt" ]; then
  CPU=$(ambil "$LOG_DIR/resource_latest.txt" 2); RAM=$(ambil "$LOG_DIR/resource_latest.txt" 3)
  DSK=$(ambil "$LOG_DIR/resource_latest.txt" 4); LOAD=$(ambil "$LOG_DIR/resource_latest.txt" 5)
else
  CPU=$(top -bn1 | awk '/Cpu\(s\)/{for(i=2;i<=NF;i++) if($i ~ /^id,?$/){printf "%.1f", 100-$(i-1)}}')
  RAM=$(free -m | awk '/^Mem:/{printf "%d/%d MB (%.1f%%)", $3,$2,$3/$2*100}')
  DSK=$(df -h / | awk 'NR==2{print $3"/"$2" ("$5")"}')
  LOAD=$(cut -d' ' -f1-3 /proc/loadavg)
fi

# ---- 5. Access log Apache (sudah disalin ke raw-data oleh 01_fetch.sh) ----
ACC_OK=0
[ -r "$ACCESS_LOG" ] && ACC_OK=1
rank(){ awk '{print $1" "$2}' | esc | awk 'NR<=5{printf "<tr><td>%s</td><td class=\"n\">%s</td></tr>\n",$2,$1}'; }

ALL_OK="PERLU PERHATIAN"; ALL_CL="bad"
if [ "$P_CL" = ok ] && [ "$B_CL" = ok ]; then ALL_OK="SEMUA SISTEM NORMAL"; ALL_CL="ok"; fi

LV_K=(tenang rendah sedang tinggi "sangat tinggi" ekstrem "sangat ekstrem")
LV_L=(Tenang Rendah Sedang Tinggi "Sangat Tinggi" Ekstrem "Sangat Ekstrem")
LV_R=("0.0 - 0.5m" "0.5 - 1.25m" "1.25 - 2.5m" "2.5 - 4.0m" "4.0 - 6.0m" "6.0 - 9.0m" "&gt; 9.0m")
LV_C=(tenang rendah sedang tinggi sangat-tinggi ekstrem sangat-ekstrem)

TMP="$OUT_DIR/.index.html.tmp"
{
cat <<EOF
<!DOCTYPE html>
<html lang="id"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="300">
<title>WSOJ Maritime Indo - Dashboard Peringatan Gelombang</title>
<style>
:root{--bg:#0a0f1c;--p:#101828;--p2:#0b1322;--ln:#1c2740;--tx:#e6ebf5;--mu:#8a97b2;--ac:#38bdf8}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--tx);font:14px/1.45 "Segoe UI",system-ui,Arial,sans-serif}
.wrap{max-width:1280px;margin:0 auto;padding:20px 22px 40px}
header{display:flex;flex-wrap:wrap;gap:12px 24px;align-items:flex-end;justify-content:space-between;margin-bottom:18px}
h1{margin:0;font-size:22px}
h2{margin:0 0 12px;font-size:16px}
.meta{display:flex;flex-wrap:wrap;gap:4px 18px;color:var(--mu);font-size:12.5px;margin-top:4px}
.chip{border:1px solid;border-radius:999px;padding:6px 14px;font-weight:700;font-size:12.5px}
.chip.ok,.hc.ok{--c:#22c55e}.chip.bad,.hc.bad{--c:#ef4444}.chip{color:var(--c);border-color:var(--c)}
.grid{display:grid;gap:12px}
.g5{grid-template-columns:repeat(5,1fr)}.g7{grid-template-columns:repeat(7,1fr)}
.hc{background:var(--p);border:1px solid var(--ln);border-top:3px solid var(--c,#38bdf8);border-radius:10px;padding:12px 14px}
.hc small{display:block;color:var(--mu);font-size:11.5px}
.hc b{display:block;font-size:20px;margin:4px 0;color:var(--c,var(--tx))}
.hc span{display:block;color:var(--mu);font-size:11.5px}
.card{background:var(--p);border:1px solid var(--ln);border-left:4px solid var(--c);border-radius:10px;padding:12px 14px}
.card b{display:block;font-size:13px}.card small{color:var(--mu);font-size:11.5px}
.card .n{display:block;margin-top:8px;font-size:30px;font-weight:800;color:var(--c);line-height:1}
.tenang{--c:#3b82f6}.rendah{--c:#22c55e}.sedang{--c:#eab308}.tinggi{--c:#f97316}
.sangat-tinggi{--c:#ef4444}.ekstrem{--c:#d946ef}.sangat-ekstrem{--c:#f1f5f9}
sec,.sec{display:block;margin-top:22px}
.note{background:var(--p);border:1px solid var(--ln);border-radius:10px;padding:12px 16px;color:#b6c1d8;font-size:13px;margin-top:18px}
.main{display:grid;grid-template-columns:minmax(300px,4fr) 7fr;gap:18px;align-items:start;margin-top:18px}
.panel{background:var(--p);border:1px solid var(--ln);border-radius:12px;padding:18px 20px}
.brow{display:grid;grid-template-columns:118px 1fr 30px;gap:10px;align-items:center;font-size:12.5px;margin-bottom:9px}
.lb{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.brow b{text-align:right}
.track{display:flex;height:14px;border-radius:7px;overflow:hidden;background:var(--p2)}
.track i{display:block;height:100%}.s1{background:#eab308}.s2{background:#f97316}.s3{background:#64748b}
.lg{color:var(--mu);font-size:12px;margin-top:10px}
.tbl{max-height:640px;overflow:auto;border:1px solid var(--ln);border-radius:10px}
table{width:100%;border-collapse:collapse;font-size:13px}
th{position:sticky;top:0;background:var(--p);text-align:left;color:var(--ac);font-size:12px;padding:11px 12px;border-bottom:1px solid var(--ln);white-space:nowrap}
td{padding:10px 12px;border-bottom:1px solid var(--ln)}td.n{text-align:right}td:first-child{white-space:nowrap}
.b{display:inline-block;white-space:nowrap;font-size:11px;font-weight:700;color:var(--c);border:1px solid var(--c);border-radius:999px;padding:2px 10px}
.b-tenang{--c:#3b82f6}.b-rendah{--c:#22c55e}.b-sedang{--c:#eab308}.b-tinggi{--c:#f97316}
.b-sangat-tinggi{--c:#ef4444}.b-ekstrem{--c:#d946ef}.b-sangat-ekstrem{--c:#f1f5f9}
.dl a{display:inline-block;margin:0 10px 8px 0;padding:9px 16px;border:1px solid var(--ac);border-radius:8px;color:var(--ac);text-decoration:none;font-weight:600}
.dl a:hover{background:var(--ac);color:#04121f}
.g3{grid-template-columns:repeat(3,1fr)}
pre{margin:0;background:var(--p2);border:1px solid var(--ln);border-radius:8px;padding:10px 12px;font:12px/1.5 Consolas,monospace;white-space:pre-wrap;word-break:break-all;color:#cbd5e1}
@media(max-width:1000px){.g5,.g3{grid-template-columns:repeat(2,1fr)}.g7{grid-template-columns:repeat(4,1fr)}.main{grid-template-columns:1fr}}
@media(max-width:560px){.g7{grid-template-columns:repeat(2,1fr)}.wrap{padding:14px 12px 30px}}
</style></head><body><div class="wrap">
<header><div><h1>WSOJ Maritime Indo: Dashboard Peringatan Gelombang</h1>
<div class="meta"><span>Sumber: BMKG Maritim</span><span>Tanggal data: $TGL</span><span>Diperbarui: $(date '+%F %T')</span><span>Sumber data: $SRC</span></div></div>
<span class="chip $ALL_CL">$ALL_OK</span></header>

<div class="sec"><h2>Status kesehatan pipeline</h2><div class="grid g5">
<div class="hc $P_CL"><small>Pipeline terakhir</small><b>$P_ST</b><span>$P_D</span></div>
<div class="hc $B_CL"><small>Backup ke server cadangan</small><b>$B_ST</b><span>$B_D</span></div>
<div class="hc $NET_CL"><small>Koneksi ke API BMKG</small><b>$NET</b><span>$NET_D</span></div>
<div class="hc"><small>CPU / RAM server</small><b>${CPU:-?}%</b><span>RAM $RAM</span></div>
<div class="hc"><small>Disk / Load</small><b>$DSK</b><span>Load $LOAD</span></div>
</div></div>

<div class="sec dl"><h2>Unduh data</h2>
EOF
if [ -s "$CSV" ]; then cp "$CSV" "$OUT_DIR/wave_warning.csv"; echo '<a href="wave_warning.csv" download>Unduh dataset bersih (CSV)</a>'; else echo '<span class="lg">CSV belum tersedia.</span>'; fi
if [ -s "$SUMMARY" ]; then cp "$SUMMARY" "$OUT_DIR/summary.txt"; echo '<a href="summary.txt" download>Unduh ringkasan (TXT)</a>'; fi
echo '</div>'

echo '<div class="sec"><h2>Jumlah wilayah per kategori</h2><div class="grid g7">'
for i in "${!LV_K[@]}"; do
  N=$(awk -F',' -v k="${LV_K[$i]}" 'NR>1 && tolower($4)==k{n++} END{print n+0}' "$CSV_USE")
  echo "<div class=\"card ${LV_C[$i]}\"><b>${LV_L[$i]}</b><small>${LV_R[$i]}</small><span class=\"n\">$N</span></div>"
done
echo '</div></div>'
echo '<div class="note"><b>Catatan Sumber Data BMKG:</b> Endpoint wave-warning.json hanya memuat wilayah berstatus peringatan dini (kategori Sedang ke atas), sehingga kategori Tenang dan Rendah biasanya bernilai 0.</div>'

echo '<div class="main"><section class="panel"><h2>Provinsi dengan peringatan terbanyak</h2>'
awk -F',' 'NR>1{t[$2]++;l=tolower($4);if(l=="sedang")s[$2]++;else if(l=="tinggi")h[$2]++;else o[$2]++}
 END{for(k in t)printf "%d\t%d\t%d\t%d\t%s\n",t[k],s[k],h[k],o[k],k}' "$CSV_USE" \
 | sort -t $'\t' -k1,1nr -k5,5 | awk 'NR<=10' | awk -F'\t' '
 function esc(s){gsub(/&/,"\\&amp;",s);gsub(/</,"\\&lt;",s);gsub(/>/,"\\&gt;",s);return s}
 NR==1{m=$1}
 {printf "<div class=\"brow\"><span class=\"lb\" title=\"%s\">%s</span><div class=\"track\"><i class=\"s1\" style=\"width:%.1f%%\"></i><i class=\"s2\" style=\"width:%.1f%%\"></i><i class=\"s3\" style=\"width:%.1f%%\"></i></div><b>%d</b></div>\n",esc($5),esc($5),$2/m*100,$3/m*100,$4/m*100,$1}'
echo '<div class="lg">Kuning: sedang. Oranye: tinggi. Abu-abu: kategori lain. 10 wilayah teratas.</div></section>'

echo "<section class=\"panel\"><h2>Status Gelombang Per Wilayah ($ROWS Wilayah)</h2><div class=\"tbl\"><table>"
echo '<thead><tr><th>DATE</th><th>REGION</th><th>AREA</th><th>WARNING_LEVEL</th><th>CODE</th><th>KATEGORI BMKG</th></tr></thead><tbody>'
awk -F',' '
 function esc(s){gsub(/&/,"\\&amp;",s);gsub(/</,"\\&lt;",s);gsub(/>/,"\\&gt;",s);return s}
 BEGIN{r["tenang"]="0.0 - 0.5m";r["rendah"]="0.5 - 1.25m";r["sedang"]="1.25 - 2.5m";r["tinggi"]="2.5 - 4.0m";r["sangat tinggi"]="4.0 - 6.0m";r["ekstrem"]="6.0 - 9.0m";r["sangat ekstrem"]="> 9.0m"}
 NR>1{lv=tolower($4);cl=lv;gsub(/[^a-z]+/,"-",cl)
  printf "<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td><span class=\"b b-%s\">%s%s</span></td></tr>\n",esc($1),esc($2),esc($3),esc($4),esc($5),cl,esc(toupper(lv)),(lv in r ? " (" esc(r[lv]) ")" : "")}' "$CSV_USE"
echo '</tbody></table></div></section></div>'

echo '<div class="sec"><h2>Access log web server (Apache)</h2>'
if [ "$ACC_OK" = 1 ]; then
  echo "<div class=\"lg\">Total request: $(wc -l < "$ACCESS_LOG")</div><div class=\"grid g3\">"
  echo '<div class="panel"><b>Status code</b><table>'; awk '{print $9}' "$ACCESS_LOG" | sort | uniq -c | sort -nr | rank; echo '</table></div>'
  echo '<div class="panel"><b>Path teratas</b><table>'; awk '{print $7}' "$ACCESS_LOG" | sort | uniq -c | sort -nr | rank; echo '</table></div>'
  echo '<div class="panel"><b>IP teratas</b><table>'; awk '{print $1}' "$ACCESS_LOG" | sort | uniq -c | sort -nr | rank; echo '</table></div></div>'
else
  echo "<div class=\"note\">Access log tidak bisa dibaca. Jalankan: sudo usermod -aG adm \$USER, lalu login ulang.</div>"
fi
echo '</div>'

echo '<div class="sec"><h2>Log terbaru</h2><div class="grid g3">'
echo '<div><small class="lg">Eksekusi pipeline</small><pre>'; logbox "$PIPE_LOG"; echo '</pre></div>'
echo '<div><small class="lg">Backup rsync (SSH)</small><pre>'; logbox "$RSYNC_LOG"; echo '</pre></div>'
echo '<div><small class="lg">Resource server</small><pre>'; logbox "$RES_LOG"; echo '</pre></div>'
echo '</div></div></div></body></html>'
} > "$TMP"

mv "$TMP" "$OUT_DIR/index.html"
chmod 640 "$OUT_DIR/index.html"
echo "[OK] Dashboard dibuat : $OUT_DIR/index.html"
