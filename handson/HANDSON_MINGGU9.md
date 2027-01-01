# Hands-on Minggu 9: Tile dan CI/CD

Sesi 1 membuat peta tetap ringan walaupun datanya 50.000 titik. Sesi 2 membuat server memperbarui diri setiap kali kode
di-push ke GitHub, lalu menutup hal yang belum sempat dibahas: kunci akses, backup terjadwal, dan pemantauan.

Ganti penanda ini dengan milikmu:

| Penanda | Contoh |
|---------|--------|
| `IP-SERVER` | `103.150.10.20` |
| `DOMAIN_KAMU` | `webgis.namadomain.id` |
| `USERNAME` | nama akun GitHub-mu |

Perhatikan baris pertama tiap blok kode: `# di laptop` atau `# di server`.

---

## Sesi 1: Tile, peta yang ringan

Dikerjakan di laptop dulu (langkah 1 sampai 5), lalu dipasang di server (langkah 6 dan 7).

### 1. Ambil kode dan pasang library baru

```bash
# di laptop, dari folder training-lmma
git fetch
git checkout minggu-9-sesi-1
cd backend
pip install -r requirements.txt     # venv harus aktif. Yang baru: pillow, untuk menggambar PNG
```

**Cek:** `python -c "import PIL; print('ok')"` mencetak `ok`.

### 2. Buat data 50.000 titik

Jalankan isi `sql/09_titik_ramai.sql` di pgAdmin sebagai `postgres`, di database `training_lmma`.

**Cek:** hasil terakhir adalah `50000`. Titiknya buatan (acak), hanya untuk latihan.

### 3. Bandingkan GeoJSON dan raster tile

```bash
# di laptop, dari folder backend
uvicorn main:app --reload
```

Buka http://localhost:8000/tile.html.

1. Pilih **Raster tile**. Catat angka di "Yang diunduh".
2. Pilih **GeoJSON sekaligus**. Catat lagi, lalu coba geser petanya.
3. Kembali ke Raster tile, centang **Tampilkan batas dan alamat tile**, lalu zoom masuk. Angka pertama (z) ikut naik.

**Cek:** di layar 1280 x 720, hasil uji kami 300 KB (16 request) untuk raster tile dan 7,9 MB (1 request) untuk GeoJSON.
Angkamu bisa sedikit berbeda karena ukuran layar.

### 4. Lihat apa yang diterima browser

Tekan F12, buka tab **Network**, lalu klik salah satu request:

- `titik-ramai.geojson`: koordinat setiap titik terbaca.
- `/tile/raster/...png`: hanya gambar, tidak ada angka koordinat.

Coba juga alamat yang tidak ada: http://localhost:8000/tile/raster/1/9/9.png. Hasilnya `404`, karena di zoom 1 hanya ada
kolom 0 dan 1.

### 5. Vector tile

Buka http://localhost:8000/tile_vektor.html. Klik sebuah titik, lalu ganti kategori.

**Cek:** popup menampilkan nama titik. Di tab Network (filter `mvt`), mengganti kategori **tidak** menambah request baru.

### 6. Pasang di server

```bash
# di server
cd ~/training-lmma
git fetch
git checkout minggu-9-sesi-1
backend/venv/bin/pip install -r backend/requirements.txt
sudo -u postgres psql -d training_lmma < sql/09_titik_ramai.sql
sudo systemctl restart webgis
```

**Cek:** `https://DOMAIN_KAMU/tile.html` tampil dan raster tile muncul.

### 7. Simpan tile di Nginx (cache)

```bash
# di server, dari ~/training-lmma
sudo cp deploy/nginx-tile-cache.conf /etc/nginx/conf.d/tile-cache.conf
sudo cp deploy/nginx-tile-lokasi.conf /etc/nginx/snippets/webgis-tile.conf
sudo nano /etc/nginx/sites-available/webgis
```

Di nano, tambahkan satu baris ini tepat di atas `location / {`:

```nginx
    include snippets/webgis-tile.conf;
```

Simpan dengan Ctrl+O, Enter, lalu keluar dengan Ctrl+X.

```bash
# di server
sudo nginx -t
sudo systemctl reload nginx
curl -s -o /dev/null -D - https://DOMAIN_KAMU/tile/raster/12/3272/2126.png | grep -i x-cache
curl -s -o /dev/null -D - https://DOMAIN_KAMU/tile/raster/12/3272/2126.png | grep -i x-cache
```

**Cek:** yang pertama `X-Cache: MISS` (baru dibuat), yang kedua `X-Cache: HIT` (diambil dari simpanan).

Data berubah tetapi tile masih lama? Tunggu paling lama 2 jam: Nginx menyimpan tile 1 jam, lalu browser menyimpannya 1 jam lagi.

---

## Troubleshoot Sesi 1

| Gejala | Penyebab | Solusi |
|--------|----------|--------|
| `No module named 'PIL'` | Pillow belum terpasang di venv | `pip install -r requirements.txt` dengan venv aktif |
| Tile 500, log: `relation "titik_ramai" does not exist` | SQL 09 belum dijalankan | Jalankan `sql/09_titik_ramai.sql` |
| `permission denied for table titik_ramai` | Skrip berhenti sebelum `GRANT` | Jalankan ulang SQL 09 sampai selesai |
| Peta kosong di zoom jauh | Titik hanya ada di Bandung | Zoom ke Bandung |
| `nginx -t`: `"proxy_cache" zone "tile" is unknown` | `tile-cache.conf` belum disalin | Ulangi perintah `cp` pertama di langkah 7 |
| Tidak ada `X-Cache` | Baris `include` belum ditulis, atau belum reload | Periksa langkah 7 |

---

## Sesi 2: CI/CD, server memperbarui diri

Prasyarat: aplikasi sudah online dari Minggu 8.

### 8. Jalankan tes di laptop

```bash
# di laptop, dari folder training-lmma
git fetch
git checkout minggu-9-sesi-2
cd backend
pip install -r requirements.txt -r requirements-dev.txt
python -m pytest -v
```

**Cek:** `7 passed`.

Coba buat gagal: di `backend/tile.py`, ubah `HTTPException(404, "Tile tidak ada")` menjadi `HTTPException(400, "Tile tidak ada")`.
Jalankan tes lagi: satu tes `FAILED` dengan pesan `assert 400 == 404`. Kembalikan, lalu pastikan `7 passed` lagi.

### 9. Siapkan repo milikmu

Workflow dan rahasianya harus ada di repo yang bisa kamu atur sendiri.

1. Buka https://github.com/IchsanFachriS/training-LMMA, klik **Fork**, lalu **hilangkan** centang "Copy the main branch only".
2. Di repo hasil fork, buka tab **Actions**, lalu klik tombol hijau untuk mengaktifkan workflow.
3. Arahkan laptop dan server ke repo milikmu:

```bash
# di laptop DAN di server, dari folder training-lmma
git remote set-url origin https://github.com/USERNAME/training-LMMA.git
git fetch
git checkout minggu-9-sesi-2
```

Sudah pernah fork sebelumnya? Branch baru tidak ikut otomatis. Kirim dari laptop:

```bash
# di laptop
git remote add mapid https://github.com/IchsanFachriS/training-LMMA.git
git fetch mapid
git push origin mapid/minggu-9-sesi-2:refs/heads/minggu-9-sesi-2
```

### 10. Isi kunci akses di server

Mulai branch ini, menambah, mengubah, dan menghapus data butuh kunci. Lakukan ini sebelum menyalakan versi baru.

```bash
# di server
openssl rand -hex 16                        # salin hasilnya
nano ~/training-lmma/backend/.env           # tambah baris: API_KEY=hasil_tadi
cd ~/training-lmma
backend/venv/bin/pip install -r backend/requirements.txt
sudo systemctl restart webgis
curl -s http://127.0.0.1:8000/api/health
```

**Cek:** `{"status":"ok"}`. Lalu:

```bash
# di server
curl -s -X DELETE http://127.0.0.1:8000/api/layer/999
curl -s -X DELETE -H "X-API-Key: KUNCI_KAMU" http://127.0.0.1:8000/api/layer/999
```

Yang pertama `Kunci akses salah atau belum diisi` (401). Yang kedua `Layer tidak ditemukan` (404): kuncinya diterima,
hanya layernya yang tidak ada. Di `layer.html`, isi kunci di kotak **Kunci akses** sebelum mengunggah.

Di laptop, tambahkan juga `API_KEY=...` di `backend/.env`. Nilainya boleh berbeda dengan di server.

### 11. Siapkan server agar bisa diperintah GitHub

```bash
# di server, dari ~/training-lmma
sudo visudo -cf deploy/sudoers-webgis
sudo install -m 440 deploy/sudoers-webgis /etc/sudoers.d/webgis
ssh-keygen -t ed25519 -f ~/.ssh/kunci_deploy -N "" -C github-actions
cat ~/.ssh/kunci_deploy.pub >> ~/.ssh/authorized_keys
bash deploy/update.sh
```

Kalau user server-mu bukan `ubuntu`, ganti dulu kata `ubuntu` di `deploy/sudoers-webgis` dan di
`.github/workflows/ci-cd.yml`.

**Cek:** `visudo` mencetak `parsed OK`, dan `update.sh` diakhiri `OK: aplikasi menjawab`.

### 12. Isi Secrets di GitHub

Di repo milikmu: **Settings > Secrets and variables > Actions**.

Tab **Secrets**, tombol **New repository secret**:

| Name | Isi | Cara mendapatkannya (di server) |
|------|-----|------|
| `SSH_HOST` | `IP-SERVER` | dari panel VPS |
| `SSH_KEY` | kunci privat, semua baris | `cat ~/.ssh/kunci_deploy` |
| `SSH_KNOWN_HOSTS` | sidik jari server | `ssh-keyscan -t ed25519 IP-SERVER` |

Tab **Variables**, tombol **New repository variable**:

| Name | Value |
|------|-------|
| `DEPLOY_AKTIF` | `ya` |

`SSH_KEY` disalin lengkap, dari `-----BEGIN` sampai `-----END OPENSSH PRIVATE KEY-----`. Setelah tersimpan, hapus kunci privat
dari server, karena hanya GitHub yang perlu memegangnya:

```bash
# di server
rm ~/.ssh/kunci_deploy
```

### 13. Push, lalu lihat server berubah sendiri

Di laptop, ubah `<h1>WebGIS LMMA</h1>` di `frontend/index.html` menjadi judul lain, lalu:

```bash
# di laptop, dari folder training-lmma
git add frontend/index.html
git commit -m "Ubah judul halaman"
git push
```

**Cek:** di tab **Actions**, job `tes` lalu `deploy` menjadi centang hijau. Buka `https://DOMAIN_KAMU`: judulnya berubah,
padahal kamu tidak login ke server.

### 14. Coba kirim kode yang rusak

Ubah lagi `404` menjadi `400` di `backend/tile.py` seperti di langkah 8, lalu commit dan push.

**Cek:** job `tes` merah, job `deploy` dilewati, dan situsmu tetap jalan dengan versi lama. Batalkan perubahan itu:

```bash
# di laptop
git revert --no-edit HEAD
git push
```

### 15. Backup otomatis setiap malam

```bash
# di server
crontab -e
```

Pilih nano kalau ditanya, lalu tambahkan satu baris di paling bawah:

```
0 2 * * * bash /home/ubuntu/training-lmma/deploy/backup.sh
```

Artinya setiap hari jam 02.00. **Cek:** `crontab -l` menampilkan baris itu, dan besok ada file baru di `ls -lh ~/backup`.
Salinan ke laptop tetap diunduh sendiri dengan `scp` (Minggu 8, langkah 19).

### 16. Pantau dari luar

Daftarkan `https://DOMAIN_KAMU/api/health` di layanan pemantau (misalnya UptimeRobot), dicek tiap 5 menit. Kamu dikirimi email
kalau balasannya bukan `200`.

**Cek:** matikan aplikasi sebentar dengan `sudo systemctl stop webgis`, tunggu email masuk, lalu `sudo systemctl start webgis`.

### Tambahan: batasi kunci deploy

Kunci deploy bisa dibuat hanya boleh menjalankan satu perintah. Buka `~/.ssh/authorized_keys` di server, cari baris yang diakhiri
`github-actions`, lalu tambahkan ini di depannya (tetap satu baris, diikuti spasi):

```
restrict,command="bash ~/training-lmma/deploy/update.sh"
```

Kalau kunci itu bocor, pemegangnya hanya bisa memicu update, tidak bisa masuk ke server.

---

## Troubleshoot Sesi 2

| Gejala | Penyebab | Solusi |
|--------|----------|--------|
| Tab Actions kosong | Workflow di fork belum diaktifkan | Tab Actions, klik tombol hijau |
| Job `deploy` dilewati padahal `tes` hijau | `DEPLOY_AKTIF` belum ada, atau ditulis di Secrets | Buat di tab **Variables**, isi `ya` |
| `Permission denied (publickey)` di job deploy | `SSH_KEY` tidak lengkap, atau kunci publik belum di server | Salin ulang, termasuk baris BEGIN dan END |
| `Host key verification failed` | `SSH_KNOWN_HOSTS` kosong atau salah IP | Ulangi `ssh-keyscan` |
| `sudo: a password is required` | `sudoers-webgis` belum dipasang | Langkah 11 |
| `Not possible to fast-forward` | Ada perubahan kode langsung di server | `git status` di server, jangan mengedit kode di server |
| `GAGAL: versi baru tidak menjawab` | Aplikasi tidak bisa menyala, sudah dikembalikan ke versi lama | `sudo journalctl -u webgis -n 50` |
| 503 `API_KEY belum diisi` | `.env` server belum punya `API_KEY` | Langkah 10 |
| `refusing to allow ... without workflow scope` saat push | Token GitHub di laptop tidak boleh mengubah workflow | Login ulang lewat browser saat diminta git |
