#!/usr/bin/env bash
# Backup database ke ~/backup (format custom pg_dump, dipulihkan dengan pg_restore).
# Pakai: bash deploy/backup.sh
set -e
mkdir -p ~/backup
FILE=~/backup/training_lmma_$(date +%F_%H%M).dump
sudo -u postgres pg_dump -Fc training_lmma > "$FILE"
ls -lh "$FILE"
# Simpan 7 backup terakhir saja
ls -1t ~/backup/training_lmma_*.dump | tail -n +8 | xargs -r rm --
