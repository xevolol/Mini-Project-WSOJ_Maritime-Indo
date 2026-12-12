#!/usr/bin/env bash
# =====================================================
# 01_fetch.sh - Tahap 1: cek jaringan + ambil data mentah
# Sumber 1: API BMKG Maritim (peringatan gelombang)
# Sumber 2: access log Apache lokal
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
TGL=$(date +%F)
RAW_DIR="$BASE/raw-data/$TGL"
OUT_FILE="$RAW_DIR/wave-warning.json"
SRC_FILE="$RAW_DIR/sumber.txt"
HOST="dataweb.bmkg.go.id"
URL="https://$HOST/maritim/fisp/multi-api/wave-warning.json"
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120.0.0.0 Safari/537.36"
ACCESS_LOG="/var/log/apache2/access.log"

mkdir -p "$RAW_DIR"

# ---------- 1. Cek jaringan (ping / nc) ----------
if nc -z -w 5 "$HOST" 443 >/dev/null 2>&1; then
  echo "[OK] Jaringan: $HOST port 443 terjangkau"
else
  echo "[WARN] Jaringan: $HOST port 443 TIDAK terjangkau"
fi

# ---------- 2. Ambil data API BMKG ----------
if curl -fsSL --max-time 90 --retry 3 --retry-delay 5 -A "$UA" -e "https://$HOST/maritim/fisp" \
     -o "$OUT_FILE.tmp" "$URL" \
   && [ -s "$OUT_FILE.tmp" ] && jq -e . "$OUT_FILE.tmp" >/dev/null 2>&1; then
  mv "$OUT_FILE.tmp" "$OUT_FILE"
  echo "ASLI" > "$SRC_FILE"
  echo "[OK] Data asli BMKG tersimpan: $OUT_FILE"
else
  rm -f "$OUT_FILE.tmp"
  cat > "$OUT_FILE" << 'SAMPLE'
{
  "regions": {
    "Laut Jawa Bagian Tengah": {
      "warning": {
        "sedang": [
          {"code": "P.J.01", "id": "Perairan Laut Jawa Bagian Tengah", "en": "Central Java Sea"}
        ]
      }
    }
  }
}
SAMPLE
  echo "SAMPEL" > "$SRC_FILE"
  echo "[WARN] API BMKG gagal, memakai data SAMPEL: $OUT_FILE"
fi

# ---------- 3. Ambil access log Apache ----------
if [ -r "$ACCESS_LOG" ]; then
  cp "$ACCESS_LOG" "$RAW_DIR/access.log"
  echo "[OK] Access log Apache tersalin: $RAW_DIR/access.log"
else
  : > "$RAW_DIR/access.log"
  echo "[WARN] Access log Apache tidak bisa dibaca: $ACCESS_LOG"
fi
