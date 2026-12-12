#!/usr/bin/env bash
set -e

BASE="$HOME/maritim_de"
WEB_DIR="/var/www/html"
TANGGAL=$(date +%Y-%m-%d)
WAKTU=$(date '+%Y-%m-%d %H:%M:%S WIB')

CSV_SRC="$BASE/clean/$TANGGAL/wave_warning.csv"
SUM_SRC="$BASE/clean/$TANGGAL/summary_$TANGGAL.txt"

TOTAL_DATA=0
C_TENANG=0
C_RENDAH=0
C_SEDANG=0
C_TINGGI=0
C_SANGAT_TINGGI=0
C_EKSTREM=0
C_SANGAT_EKSTREM=0
TABLE_HEAD=""
TABLE_ROWS=""

if [ -f "$CSV_SRC" ]; then
  cp "$CSV_SRC" "$WEB_DIR/wave_warning.csv"
  STATUS_TEXT="HEALTHY - Pipeline Aktif ($TOTAL_DATA Wilayah Peringatan)"
  STATUS_CLASS="status-ok"

  TOTAL_DATA=$(awk -F',' 'NR>1 && NF>0 {c++} END {print c+0}' "$CSV_SRC")
  STATUS_TEXT="HEALTHY - Pipeline Aktif ($TOTAL_DATA Wilayah)"

  C_TENANG=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="tenang") c++} END {print c+0}' "$CSV_SRC")
  C_RENDAH=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="rendah") c++} END {print c+0}' "$CSV_SRC")
  C_SEDANG=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="sedang") c++} END {print c+0}' "$CSV_SRC")
  C_TINGGI=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="tinggi") c++} END {print c+0}' "$CSV_SRC")
  C_SANGAT_TINGGI=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="sangat tinggi") c++} END {print c+0}' "$CSV_SRC")
  C_EKSTREM=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="ekstrem") c++} END {print c+0}' "$CSV_SRC")
  C_SANGAT_EKSTREM=$(awk -F',' 'NR>1 && NF>0 {l=tolower($4); gsub(/^[ \t"]+|[ \t"]+$/,"",l); if(l=="sangat ekstrem") c++} END {print c+0}' "$CSV_SRC")

  TABLE_HEAD=$(awk -F',' 'NR==1 {
    printf "<tr>"
    for(i=1; i<=NF; i++) {
      gsub(/^"|"$/, "", $i)
      printf "<th>%s</th>", toupper($i)
    }
    printf "<th>KATEGORI BMKG</th></tr>\n"
  }' "$CSV_SRC")

  TABLE_ROWS=$(awk -F',' 'NR>1 && NF>0 {
    l = tolower($4); gsub(/^[ \t"]+|[ \t"]+$/, "", l)
    badge = "<span class=\"pill p-nodata\">NO DATA</span>"
    if (l == "tenang") badge = "<span class=\"pill p-tenang\">TENANG (0.0 - 0.5m)</span>"
    else if (l == "rendah") badge = "<span class=\"pill p-rendah\">RENDAH (0.5 - 1.25m)</span>"
    else if (l == "sedang") badge = "<span class=\"pill p-sedang\">SEDANG (1.25 - 2.5m)</span>"
    else if (l == "tinggi") badge = "<span class=\"pill p-tinggi\">TINGGI (2.5 - 4.0m)</span>"
    else if (l == "sangat tinggi") badge = "<span class=\"pill p-stinggi\">SANGAT TINGGI (4.0 - 6.0m)</span>"
    else if (l == "ekstrem") badge = "<span class=\"pill p-ekstrem\">EKSTREM (6.0 - 9.0m)</span>"
    else if (l == "sangat ekstrem") badge = "<span class=\"pill p-sekstrem\">SANGAT EKSTREM (&gt; 9.0m)</span>"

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
    .container { max-width: 1240px; margin: auto; }
    .topbar { display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 12px; border-bottom: 1px solid #1e293b; padding-bottom: 16px; margin-bottom: 20px; }
    h1 { margin: 0; font-size: 1.5rem; color: #38bdf8; }
    .status-ok { background: #064e3b; color: #34d399; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 0.85rem; }
    .status-warn { background: #78350f; color: #fbbf24; padding: 6px 14px; border-radius: 999px; font-weight: 700; font-size: 0.85rem; }

    .legend-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(145px, 1fr)); gap: 10px; margin-bottom: 20px; }
    .leg-card { background: #111827; border: 1px solid #1e293b; border-radius: 10px; padding: 12px 14px; border-left: 5px solid #64748b; }
    .leg-title { font-size: 0.82rem; font-weight: 700; display: flex; align-items: center; gap: 6px; }
    .leg-range { font-size: 0.72rem; color: #94a3b8; margin-top: 2px; }
    .leg-count { font-size: 1.5rem; font-weight: 800; margin-top: 6px; }

    .main-grid { display: grid; grid-template-columns: 1fr 2.3fr; gap: 18px; }
    @media (max-width: 900px) { .main-grid { grid-template-columns: 1fr; } }
    .card { background: #111827; border: 1px solid #1e293b; border-radius: 10px; padding: 18px; }
    pre { background: #070b14; padding: 12px; border-radius: 8px; overflow-x: auto; color: #cbd5e1; font-size: 0.8rem; max-height: 410px; }
    .btn { display: block; text-align: center; background: #0284c7; color: #fff; text-decoration: none; padding: 10px; border-radius: 8px; font-weight: 700; margin-top: 12px; }
    .search-box { background: #070b14; border: 1px solid #334155; color: #fff; padding: 7px 12px; border-radius: 6px; width: 220px; }
    .table-wrap { overflow: auto; max-height: 460px; border: 1px solid #1e293b; border-radius: 8px; margin-top: 10px; }
    table { width: 100%; border-collapse: collapse; font-size: 0.84rem; }
    th, td { text-align: left; padding: 9px 11px; border-bottom: 1px solid #1e293b; }
    th { background: #0f172a; color: #38bdf8; position: sticky; top: 0; }

    .pill { padding: 3px 9px; border-radius: 999px; font-size: 0.72rem; font-weight: 700; white-space: nowrap; }
    .p-tenang { background: #1e3a8a; color: #93c5fd; }
    .p-rendah { background: #064e3b; color: #6ee7b7; }
    .p-sedang { background: #713f12; color: #fde047; }
    .p-tinggi { background: #7c2d12; color: #fdba74; }
    .p-stinggi { background: #7f1d1d; color: #fca5a5; }
    .p-ekstrem { background: #701a75; color: #f5d0fe; }
    .p-sekstrem { background: #000000; color: #f8fafc; border: 1px solid #475569; }
    .p-nodata { background: #334155; color: #cbd5e1; }
    .note { background: #0f172a; border: 1px solid #1e293b; color: #94a3b8; font-size: 0.78rem; padding: 10px 14px; border-radius: 8px; margin-bottom: 18px; }
  </style>
</head>
<body>
  <div class="container">
    <div class="topbar">
      <div>
        <h1>WSOJ Maritime Indo - Live Monitoring Portal</h1>
        <small style="color:#94a3b8;">Klasifikasi Tinggi Gelombang Standar BMKG (Sumber: wave-warning.json)</small>
      </div>
      <span class="$STATUS_CLASS">$STATUS_TEXT</span>
    </div>

    <div class="legend-grid">
      <div class="leg-card" style="border-left-color:#3b82f6;"><div class="leg-title">Tenang</div><div class="leg-range">0.0 - 0.5m</div><div class="leg-count" style="color:#60a5fa;">$C_TENANG</div></div>
      <div class="leg-card" style="border-left-color:#22c55e;"><div class="leg-title">Rendah</div><div class="leg-range">0.5 - 1.25m</div><div class="leg-count" style="color:#4ade80;">$C_RENDAH</div></div>
      <div class="leg-card" style="border-left-color:#eab308;"><div class="leg-title">Sedang</div><div class="leg-range">1.25 - 2.5m</div><div class="leg-count" style="color:#facc15;">$C_SEDANG</div></div>
      <div class="leg-card" style="border-left-color:#f97316;"><div class="leg-title">Tinggi</div><div class="leg-range">2.5 - 4.0m</div><div class="leg-count" style="color:#fb923c;">$C_TINGGI</div></div>
      <div class="leg-card" style="border-left-color:#ef4444;"><div class="leg-title">Sangat Tinggi</div><div class="leg-range">4.0 - 6.0m</div><div class="leg-count" style="color:#f87171;">$C_SANGAT_TINGGI</div></div>
      <div class="leg-card" style="border-left-color:#d946ef;"><div class="leg-title">Ekstrem</div><div class="leg-range">6.0 - 9.0m</div><div class="leg-count" style="color:#e879f9;">$C_EKSTREM</div></div>
      <div class="leg-card" style="border-left-color:#000000;"><div class="leg-title">Sangat Ekstrem</div><div class="leg-range">&gt; 9.0m</div><div class="leg-count" style="color:#e2e8f0;">$C_SANGAT_EKSTREM</div></div>
    </div>

    <div class="note">
      <strong>Catatan Sumber Data BMKG:</strong> Endpoint API <code>wave-warning.json</code> hanya mempublikasikan wilayah perairan yang berstatus peringatan dini gelombang (kategori <b>Sedang</b> ke atas). Wilayah kategori <b>Tenang</b> dan <b>Rendah</b> tidak disertakan dalam feed peringatan dini BMKG.
    </div>

    <div class="main-grid">
      <div class="card">
        <h3 style="margin-top:0;">Ringkasan Statistik</h3>
        <pre>$SUMMARY_CONTENT</pre>
        <a class="btn" href="wave_warning.csv" download>Unduh Dataset Bersih (CSV)</a>
      </div>

      <div class="card">
        <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:8px;">
          <h3 style="margin:0;">Status Gelombang Per Wilayah ($TOTAL_DATA Wilayah)</h3>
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

echo "[WEB] Dashboard legenda 7 tingkat BMKG berhasil di-generate ke $WEB_DIR/index.html"
