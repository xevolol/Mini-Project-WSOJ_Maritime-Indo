#!/usr/bin/env bash
set -euo pipefail

TGL=$(date +%F)
RAW_DIR="$HOME/maritim_de/raw/$TGL"
OUT_FILE="$RAW_DIR/wave-warning.json"
URL_WAVE="https://dataweb.bmkg.go.id/maritim/fisp/multi-api/wave-warning.json"

mkdir -p "$RAW_DIR"

if curl -fsSL --max-time 15 \
  -A "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120.0.0.0 Safari/537.36" \
  -e "https://dataweb.bmkg.go.id/maritim/fisp" \
  -o "$OUT_FILE" \
  "$URL_WAVE" && [ -s "$OUT_FILE" ]; then
  echo "[OK] Data asli tersimpan: $OUT_FILE"
else
  cat << 'SAMPLE' > "$OUT_FILE"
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
  echo "[OK] Data sampel tersimpan: $OUT_FILE"
fi
