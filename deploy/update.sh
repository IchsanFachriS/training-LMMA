#!/usr/bin/env bash
# Memperbarui aplikasi di server secara manual (Minggu 9 diotomatisasi dengan CI/CD).
# Pakai: bash deploy/update.sh   (dari folder ~/training-lmma)
set -e
cd "$(dirname "$0")/.."
git pull
backend/venv/bin/pip install -r backend/requirements.txt
sudo systemctl restart webgis
sleep 2
curl -fsS -o /dev/null http://127.0.0.1:8000/api/lokasi && echo "OK: aplikasi menjawab" || { echo "GAGAL: cek sudo journalctl -u webgis -n 50"; exit 1; }
