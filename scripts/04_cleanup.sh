#!/usr/bin/env bash
set -euo pipefail

BASE="$HOME/maritim_de"
RETENTION_DAYS=7

find "$BASE/raw" -mindepth 1 -maxdepth 1 -type d -mtime +$RETENTION_DAYS -exec rm -rf {} +
find "$BASE/clean" -mindepth 1 -maxdepth 1 -type d -mtime +$RETENTION_DAYS -exec rm -rf {} +

echo "[OK] Cleanup selesai: folder raw & clean lebih dari $RETENTION_DAYS hari dihapus."
