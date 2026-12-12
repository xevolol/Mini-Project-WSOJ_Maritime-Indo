# Pipeline Data Maritim (WSOJ)

Skrip Data Engineer untuk mengambil data peringatan gelombang maritim BMKG, membersihkan ke CSV, membuat ringkasan, dan mengarsipkan backup.

## Struktur Skrip
- `scripts/01_fetch.sh`: Ambil data API BMKG (dengan fallback data sampel jika terblokir/403).
- `scripts/02_clean.sh`: Bersihkan data JSON menjadi CSV.
- `scripts/03_backup.sh`: Buat ringkasan statistik dan arsip `.tar.gz`.
