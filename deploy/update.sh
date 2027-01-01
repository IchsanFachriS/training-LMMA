#!/usr/bin/env bash
# Memperbarui aplikasi di server. Dijalankan GitHub Actions (Minggu 9) atau manual.
# Pakai: bash deploy/update.sh
# Kalau versi baru tidak menjawab, aplikasi dikembalikan ke versi sebelumnya.
set -e
cd "$(dirname "$0")/.."

pasang() { backend/venv/bin/pip install -q -r backend/requirements.txt && sudo systemctl restart webgis; }

cek() {
  for i in 1 2 3 4 5 6 7 8 9 10; do
    sleep 2
    curl -fsS -o /dev/null http://127.0.0.1:8000/api/health 2>/dev/null && return 0
  done
  return 1
}

# Ditulis sebagai fungsi: bash membacanya sampai habis dulu, jadi aman walau git pull mengubah file ini
perbarui() {
  LAMA=$(git rev-parse HEAD)
  git pull --ff-only
  if pasang && cek; then
    echo "OK: aplikasi menjawab, versi $(git rev-parse --short HEAD)"
    exit 0
  fi
  echo "GAGAL: versi baru tidak menjawab. Kembali ke versi sebelumnya."
  git reset --hard "$LAMA"
  pasang && cek && echo "Versi lama sudah jalan lagi. Penyebabnya: sudo journalctl -u webgis -n 50"
  exit 1
}
perbarui
