#!/usr/bin/env bash
set -euo pipefail

TANGGAL=$(date +%F)
RAW_JSON="$HOME/maritim_de/raw/$TANGGAL/wave-warning.json"
CLEAN_DIR="$HOME/maritim_de/clean/$TANGGAL"
CSV_OUT="$CLEAN_DIR/wave_warning.csv"

mkdir -p "$CLEAN_DIR"
echo "Date,Area,Warning_Level,Wave_Height,Valid_Until" > "$CSV_OUT"

if command -v jq >/dev/null 2>&1 && jq -e . "$RAW_JSON" >/dev/null 2>&1; then
  jq -r --arg d "$TANGGAL" '
    (if type == "array" then .
     elif type == "object" then (.data // .warnings // .features // .items // [.. | objects | select(has("area") or has("wilayah") or has("warning") or has("peringatan") or has("wave") or has("gelombang"))])
     else [] end)[]
    | [
        $d,
        (.area // .wilayah // .name // .region // .properties.area // .properties.wilayah // "N/A"),
        (.warning // .peringatan // .status // .level // .category // .properties.warning // "N/A"),
        (.wave_height // .gelombang // .wave // .tinggi_gelombang // .properties.wave // "N/A"),
        (.valid_until // .berlaku_hingga // .expired // .end_date // .properties.valid_until // "N/A")
      ]
    | map(tostring | gsub("[\r\n]+"; " ") | gsub(","; ";"))
    | @csv
  ' "$RAW_JSON" >> "$CSV_OUT"
else
  grep -Eo '"(area|wilayah|warning|peringatan|status|wave|gelombang)[^"]*"[[:space:]]*:[[:space:]]*"[^"]*"' "$RAW_JSON" \
    | sed 's/"//g' \
    | awk -v d="$TANGGAL" -F':' '{
        gsub(/^[ \t]+|[ \t]+$/, "", $1);
        gsub(/^[ \t]+|[ \t]+$/, "", $2);
        print d "," $2 "," $1 ",-,-"
      }' >> "$CSV_OUT"
fi

echo "[OK] CSV bersih: $CSV_OUT"
