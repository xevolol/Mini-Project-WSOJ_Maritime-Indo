#!/usr/bin/env bash
# =====================================================
# publish_pages.sh - Salin dashboard server ke GitHub Pages (branch gh-pages)
# Dijalankan cron (budi) terpisah dari pipeline: kalau gagal, pipeline
# dan dashboard lokal tidak terpengaruh. Tidak menyentuh branch main.
# Token dibaca dari file berizin 600, tidak disimpan di config git.
# =====================================================
set -uo pipefail
umask 077

WEB="/var/www/html/dashboard"
WORK="/home/budi/pages"                                  # repo kerja khusus Pages
TOKEN_FILE="/home/budi/.config/wsoj/pages_token"
GH_USER="xevolol"
REPO_URL="https://github.com/xevolol/Mini-Project-WSOJ_Maritime-Indo.git"
LOG="/home/budi/logs/pages.log"
STATUS="/home/budi/logs/pages_status.txt"

waktu() { date '+%Y-%m-%d %H:%M:%S'; }
catat() { echo "[$(waktu)] $*" >> "$LOG"; }
gagal() { catat "GAGAL: $1"; echo "GAGAL|$(waktu)|$1" > "$STATUS"; exit 0; }

[ -s "$TOKEN_FILE" ] || gagal "file token tidak ada: $TOKEN_FILE"
[ -s "$WEB/index.html" ] || gagal "dashboard belum ada"
TOKEN=$(head -n 1 "$TOKEN_FILE" | tr -d '[:space:]')
AUTH=$(printf '%s:%s' "$GH_USER" "$TOKEN" | base64 -w0)

mkdir -p "$WORK"
cd "$WORK" || gagal "tidak bisa masuk $WORK"
if [ ! -d .git ]; then
  git init -q
  git config user.name "WSOJ server (budi)"
  git config user.email "budi@wsoj.local"
fi

# Isi branch gh-pages = salinan dashboard terbaru (satu commit, ditimpa tiap kali)
git checkout -q --orphan tmp-pages 2>/dev/null || git checkout -q tmp-pages
git rm -rq --cached . 2>/dev/null; find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp "$WEB/index.html" index.html
for f in wave_warning.csv summary.txt; do [ -s "$WEB/$f" ] && cp "$WEB/$f" "$f"; done
touch .nojekyll
chmod 644 ./* .nojekyll
git add -A
git commit -qm "Dashboard otomatis $(waktu)" || gagal "commit gagal"
git branch -D gh-pages >/dev/null 2>&1; git branch -qm gh-pages

if timeout 60 git -c http.extraHeader="Authorization: Basic $AUTH" push -q -f "$REPO_URL" gh-pages:gh-pages >> "$LOG" 2>&1; then
  catat "BERHASIL: dashboard dikirim ke gh-pages"
  echo "BERHASIL|$(waktu)|gh-pages diperbarui" > "$STATUS"
else
  gagal "push ke GitHub gagal (cek internet/token)"
fi
