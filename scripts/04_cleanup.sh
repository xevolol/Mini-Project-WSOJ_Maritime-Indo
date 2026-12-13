#!/usr/bin/env bash
# =====================================================
# 04_cleanup.sh - Hapus data lama (retensi)
# =====================================================
set -euo pipefail

BASE="/home/budi/datapipeline"
RETENTION_DAYS=7

find "$BASE/raw-data"   -mindepth 1 -maxdepth 1 -type d -mtime +$RETENTION_DAYS -exec rm -rf {} +
find "$BASE/clean-data" -mindepth 1 -maxdepth 1 -type d -mtime +$RETENTION_DAYS -exec rm -rf {} +
find "$BASE/backups"    -maxdepth 1 -type f -name "*.tar.gz" -mtime +30 -delete

echo "[OK] Cleanup: folder data > $RETENTION_DAYS hari & arsip > 30 hari dihapus"
