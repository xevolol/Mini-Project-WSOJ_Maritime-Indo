# Pipeline Data Engineering — BMKG Wave Warning

Pipeline ETL berbasis Bash di Linux untuk mengambil, membersihkan, meringkas, mengarsipkan, dan merotasi data peringatan gelombang maritim BMKG secara otomatis.

## Struktur Folder
- `scripts/` : Skrip utama (`01_fetch.sh`, `02_clean.sh`, `03_summary_backup.sh`, `04_cleanup.sh`, `run_all.sh`)
- `raw/`     : Data mentah JSON harian dari API BMKG
- `clean/`   : Hasil transformasi CSV dan ringkasan statistik harian
- `backup/`  : Arsip kompresi `.tar.gz` harian
- `logs/`    : Catatan eksekusi pipeline

## Jalankan Manual
~/maritim_de/scripts/run_all.sh

## Jadwal Otomatis
Berjalan otomatis setiap hari pukul 06:00 melalui cron.
