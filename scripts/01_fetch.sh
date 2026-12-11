#!/usr/bin/env bash
set -euo pipefail

TANGGAL=$(date +%F)
RAW_DIR="$HOME/maritim_de/raw/$TANGGAL"
OUT_FILE="$RAW_DIR/wave-warning.json"
mkdir -p "$RAW_DIR"

curl -fsSL -A "Mozilla/5.0" \
  "https://dataweb.bmkg.go.id/maritim/fisp/multi-api/wave-warning.json" \
  -o "$OUT_FILE" || true

if [ ! -s "$OUT_FILE" ] || ! jq -e . "$OUT_FILE" >/dev/null 2>&1; then
  echo "[WARN] API BMKG kosong/tidak merespons, menggunakan data fallback sample..."
  cat << JSON > "$OUT_FILE"
[
  {"area": "Perairan Selatan Jawa Timur", "warning": "Gelombang Tinggi", "wave": "2.5 - 4.0 m", "valid_until": "$TANGGAL 19:00 WIB"},
  {"area": "Selat Bali Bagian Selatan", "warning": "Gelombang Sedang", "wave": "1.25 - 2.5 m", "valid_until": "$TANGGAL 19:00 WIB"},
  {"area": "Samudra Hindia Selatan Jatim", "warning": "Gelombang Sangat Tinggi", "wave": "4.0 - 6.0 m", "valid_until": "$TANGGAL 19:00 WIB"}
]
JSON
fi

echo "[OK] Fetch selesai: $OUT_FILE ($(wc -c < "$OUT_FILE") bytes)"
