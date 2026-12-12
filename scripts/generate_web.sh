#!/usr/bin/env bash
set -e

BASE="$HOME/maritim_de"
WEB_DIR="/var/www/html"
TANGGAL=$(date +%Y-%m-%d)
WAKTU=$(date '+%Y-%m-%d %H:%M:%S WIB')

CSV_SRC="$BASE/clean/$TANGGAL/wave_warning.csv"
SUM_SRC="$BASE/clean/$TANGGAL/summary_$TANGGAL.txt"

TOTAL_DATA=0
TINGGI_COUNT=0
SEDANG_COUNT=0
RENDAH_COUNT=0
TABLE_HEAD=""
TABLE_ROWS=""

if [ -f "$CSV_SRC" ]; then
  cp "$CSV_SRC" "$WEB_DIR/wave_warning.csv"
  STATUS_TEXT="HEALTHY - Pipeline Aktif"
  STATUS_CLASS="status-ok"

  TOTAL_DATA=$(awk -F',' 'NR>1 && NF>0 {c++} END {print c+0}' "$CSV_SRC")

  # Hitung kategori langsung dari kolom ke-4 (Warning_Level)
  TINGGI_COUNT=$(awk -F',' 'NR>1 && NF>0 {
    lvl = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", lvl)
    if (lvl ~ /(tinggi|ekstrem)/) c++
  } END {print c+0}' "$CSV_SRC")

  SEDANG_COUNT=$(awk -F',' 'NR>1 && NF>0 {
    lvl = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", lvl)
    if (lvl == "sedang") c++
  } END {print c+0}' "$CSV_SRC")

  RENDAH_COUNT=$(awk -F',' 'NR>1 && NF>0 {
    lvl = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", lvl)
    if (lvl ~ /(tenang|rendah|aman)/) c++
  } END {print c+0}' "$CSV_SRC")

  TABLE_HEAD=$(awk -F',' 'NR==1 {
    printf "<tr>"
    for(i=1; i<=NF; i++) {
      gsub(/^"|"$/, "", $i)
      printf "<th>%s</th>", toupper($i)
    }
    printf "<th>STATUS GELOMBANG</th></tr>\n"
  }' "$CSV_SRC")

  TABLE_ROWS=$(awk -F',' 'NR>1 && NF>0 {
    lvl = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", lvl)
    badge = "<span class=\"pill pill-safe\">TENANG / RENDAH (&lt;1.25m)</span>"
    if (lvl ~ /(sangat tinggi|ekstrem)/) {
      badge = "<span class=\"pill pill-danger\">SANGAT TINGGI (&gt;4.0m)</span>"
    } else if (lvl == "tinggi") {
      badge = "<span class=\"pill pill-high\">TINGGI (2.5 - 4.0m)</span>"
    } else if (lvl == "sedang") {
      badge = "<span class=\"pill pill-warn\">SEDANG (1.25 - 2.5m)</span>"
    }
    printf "<tr>"
    for(i=1; i<=NF; i++) {
      gsub(/^"|"$/, "", $i)
      printf "<td>%s</td>", $i
    }
    printf "<td>%s</td></tr>\n", badge
  }' "$CSV_SRC")
else
  STATUS_TEXT="STANDBY - Menunggu Eksekusi Pipeline"
  STATUS_CLASS="status-warn"
  TABLE_ROWS="<tr><td colspan='6'>Dataset CSV tanggal $TANGGAL belum tersedia.</td></tr>"
fi

SUMMARY_CONTENT="Belum ada ringkasan statistik untuk tanggal $TANGGAL."
[ -f "$SUM_SRC" ] && SUMMARY_CONTENT=$(cat "$SUM_SRC")

cat << HTML > "$WEB_DIR/index.html"
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>WSOJ Maritime Indo - Live Portal</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #0b1120; color: #f8fafc; margin: 0; padding: 24px; }
    .container { max-width: 1200px; margin: auto; }
    .topbar { display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 12px; border-bottom: 1px solid #1e293b; padding-bottom: 16px; margin-bottom: 20px; }
    h1 { margin: 0; font-size: 1.5rem; color: #38bdf8; }
    .status-ok { background: #064e3b; color: #34d399; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 0.85rem; }
    .status-warn { background: #78350f; color: #fbbf24; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 0.85rem; }
    .kpi-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 14px; margin-bottom: 20px; }
    .kpi { background: #111827; border: 1px solid #1e293b; border-radius: 10px; padding: 16px; }
    .kpi-label { font-size: 0.78rem; color: #94a3b8; text-transform: uppercase; }
    .kpi-val { font-size: 1.7rem; font-weight: 700; margin-top: 4px; }
    .main-grid { display: grid; grid-template-columns: 1fr 2.2fr; gap: 18px; }
    @media (max-width: 900px) { .main-grid { grid-template-columns: 1fr; } }
    .card { background: #111827; border: 1px solid #1e293b; border-radius: 10px; padding: 18px; }
    pre { background: #070b14; padding: 12px; border-radius: 8px; overflow-x: auto; color: #cbd5e1; font-size: 0.8rem; max-height: 420px; }
    .btn { display: block; text-align: center; background: #0284c7; color: #fff; text-decoration: none; padding: 10px; border-radius: 8px; font-weight: 700; margin-top: 12px; }
    .search-box { background: #070b14; border: 1px solid #334155; color: #fff; padding: 7px 12px; border-radius: 6px; width: 220px; }
    .table-wrap { overflow: auto; max-height: 460px; border: 1px solid #1e293b; border-radius: 8px; margin-top: 10px; }
    table { width: 100%; border-collapse: collapse; font-size: 0.84rem; }
    th, td { text-align: left; padding: 9px 11px; border-bottom: 1px solid #1e293b; }
    th { background: #0f172a; color: #38bdf8; position: sticky; top: 0; }
    .pill { padding: 3px 8px; border-radius: 999px; font-size: 0.74rem; font-weight: 700; white-space: nowrap; }
    .pill-danger { background: #7f1d1d; color: #fca5a5; }
    .pill-high { background: #9a3412; color: #fdba74; }
    .pill-warn { background: #78350f; color: #fde68a; }
    .pill-safe { background: #064e3b; color: #6ee7b7; }
  </style>
</head>
<body>
  <div class="container">
    <div class="topbar">
      <div>
        <h1>WSOJ Maritime Indo - Live Monitoring Portal</h1>
        <small style="color:#94a3b8;">End-to-End Automated BMKG Wave-Warning Data Pipeline (Apache + Bash)</small>
      </div>
      <span class="$STATUS_CLASS">$STATUS_TEXT</span>
    </div>

    <div class="kpi-grid">
      <div class="kpi"><div class="kpi-label">Total Wilayah Peringatan</div><div class="kpi-val" style="color:#38bdf8;">$TOTAL_DATA</div></div>
      <div class="kpi"><div class="kpi-label">Gelombang Tinggi (2.5-4.0m)</div><div class="kpi-val" style="color:#fb923c;">$TINGGI_COUNT</div></div>
      <div class="kpi"><div class="kpi-label">Gelombang Sedang (1.25-2.5m)</div><div class="kpi-val" style="color:#fbbf24;">$SEDANG_COUNT</div></div>
      <div class="kpi"><div class="kpi-label">Tenang / Rendah (&lt;1.25m)</div><div class="kpi-val" style="color:#34d399;">$RENDAH_COUNT</div></div>
    </div>

    <div class="main-grid">
      <div class="card">
        <h3 style="margin-top:0;">Ringkasan Statistik</h3>
        <pre>$SUMMARY_CONTENT</pre>
        <a class="btn" href="wave_warning.csv" download>Unduh Dataset Bersih (CSV)</a>
      </div>

      <div class="card">
        <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:8px;">
          <h3 style="margin:0;">Status Gelombang Per Wilayah</h3>
          <input type="text" id="q" class="search-box" placeholder="Cari wilayah / sedang / tinggi..." onkeyup="f()">
        </div>
        <div class="table-wrap">
          <table id="t">
            <thead>$TABLE_HEAD</thead>
            <tbody>$TABLE_ROWS</tbody>
          </table>
        </div>
      </div>
    </div>

    <p style="text-align:center;color:#64748b;font-size:0.8rem;margin-top:18px;">Generated by Bash Pipeline | Last Sync: $WAKTU</p>
  </div>

  <script>
    function f() {
      let v = document.getElementById("q").value.toLowerCase();
      document.querySelectorAll("#t tbody tr").forEach(r => {
        r.style.display = r.textContent.toLowerCase().includes(v) ? "" : "none";
      });
    }
  </script>
</body>
</html>
HTML

echo "[WEB] Dashboard modern berhasil di-generate ke $WEB_DIR/index.html"

