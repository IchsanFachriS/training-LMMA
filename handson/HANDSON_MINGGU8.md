# Hands-on Minggu 8: Deployment ke VPS

Tujuan: aplikasi WebGIS yang selama ini jalan di `http://localhost:8000` dipindah ke VPS, lalu bisa dibuka siapa saja lewat
`https://DOMAIN_KAMU`. Kerjakan berurutan. Setiap langkah punya **Cek** supaya kamu tahu langkah itu sudah benar sebelum lanjut.

Ganti dua penanda ini dengan milikmu di semua perintah:

| Penanda | Contoh | Dari mana |
|---------|--------|-----------|
| `IP-SERVER` | `103.150.10.20` | Panel penyedia VPS |
| `DOMAIN_KAMU` | `webgis.namadomain.id` | Domain yang sudah dibeli (Sesi 2) |

Asumsi server: **Ubuntu 24.04**, RAM minimal **2 GB** (memasang GeoPandas butuh memori). Penyedia VPS memberi user
`ubuntu` (sudah punya hak `sudo`) beserta password-nya di panel. Kalau penyedia VPS-mu memberi nama user lain,
ganti kata `ubuntu` di semua perintah dan di `deploy/webgis.service`.

Perintah ditulis di dua tempat, perhatikan awal blok kodenya:

- `# di laptop`: terminal di laptopmu (PowerShell / Terminal).
- `# di server`: terminal setelah `ssh` masuk ke VPS.

---

## Sesi 1: Menyiapkan server dan menjalankan aplikasi

### 1. Masuk pertama kali sebagai ubuntu

```bash
# di laptop
ssh ubuntu@IP-SERVER
```

Ketik `yes` saat ditanya fingerprint, lalu password dari panel penyedia VPS. Saat mengetik password **tidak muncul
apa-apa** di layar, itu normal. Paling aman: salin password dari panel, tempel (Cmd+V / klik kanan), lalu Enter.

```bash
# di server
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone Asia/Jakarta
```

**Cek:** prompt berubah menjadi `ubuntu@...`, `date` menampilkan jam WIB, dan `lsb_release -a` menampilkan Ubuntu 24.04.

### 2. Pastikan user ubuntu punya hak sudo

Kita tidak bekerja sebagai `root`. User `ubuntu` adalah user biasa: perintah admin harus diawali `sudo`, jadi kita
selalu sadar saat sedang mengubah sistem, dan satu salah ketik tidak langsung merusak server.

```bash
# di server
groups
sudo whoami
```

**Cek:** `groups` memuat `sudo`, dan `sudo whoami` menjawab `root`.

### 3. Pasang SSH key dari laptop

```bash
# di laptop: buat kunci (sekali saja). Tekan Enter untuk lokasi bawaan, boleh isi passphrase
ssh-keygen -t ed25519 -C "laptop-kamu"

# macOS / Linux: salin kunci publik ke server
ssh-copy-id ubuntu@IP-SERVER

```

Windows tidak punya `ssh-copy-id`. Pakai perintah di bawah (satu baris), sesuai jenis terminalnya:

```bat
:: Command Prompt (prompt: C:\Users\nama>)
type %USERPROFILE%\.ssh\id_ed25519.pub | ssh ubuntu@IP-SERVER "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

```powershell
# PowerShell (prompt: PS C:\Users\nama>)
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh ubuntu@IP-SERVER "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

**Cek:** buka terminal baru, jalankan `ssh ubuntu@IP-SERVER`. Kamu masuk **tanpa ditanya password server**
(paling-paling ditanya passphrase kunci). Kalau masih ditanya password server, kuncinya belum terpasang.

### 4. Matikan login password dan login root

Lakukan ini **hanya setelah langkah 3 berhasil**. Biarkan satu terminal tetap login selama mengubah konfigurasi, supaya
kalau ada yang salah kamu tidak terkunci di luar.

```bash
# di server, sebagai ubuntu
sudo nano /etc/ssh/sshd_config.d/00-keamanan.conf
```

Nama file diawali `00` dengan sengaja. SSH membaca file di folder ini urut abjad dan memakai nilai **pertama** yang
ditemukan. Banyak VPS sudah punya `50-cloud-init.conf` berisi `PasswordAuthentication yes`; kalau file kita bernama
`99-...`, pengaturan kita kalah dan login password tetap terbuka.

Isi file:

```
PasswordAuthentication no
PermitRootLogin no
```

```bash
sudo sshd -t && sudo systemctl restart ssh
sudo sshd -T | grep -Ei "passwordauthentication|permitrootlogin"
```

**Cek:** perintah terakhir menampilkan `passwordauthentication no` dan `permitrootlogin no`. Lalu dari terminal baru di laptop, `ssh root@IP-SERVER` ditolak (`Permission denied (publickey)`), sedangkan
`ssh ubuntu@IP-SERVER` tetap bisa masuk.

### 5. Nyalakan firewall

```bash
# di server
sudo ufw allow OpenSSH      # WAJIB sebelum enable, kalau tidak koneksi SSH ikut terblokir
sudo ufw enable
sudo ufw status
```

**Cek:** status `active`, dan hanya `OpenSSH` yang `ALLOW`. Port 8000 dan 5432 sengaja tidak dibuka.

Pertanyaan: kenapa port 5432 (PostgreSQL) tidak perlu dibuka, padahal aplikasinya memakai database?

### 6. Pasang Python, Git, PostgreSQL, dan PostGIS

```bash
# di server
sudo apt install -y python3-venv python3-pip git postgresql postgresql-contrib postgis
```

**Cek:**

```bash
python3 --version                 # Python 3.12.x
psql --version                    # psql (PostgreSQL) 16.x
sudo systemctl status postgresql  # active
```

### 7. Ambil kode dari GitHub

```bash
# di server
cd ~
git clone -b minggu-8-sesi-1 https://github.com/IchsanFachriS/training-LMMA.git training-lmma
cd training-lmma
git branch
```

**Cek:** `git branch` menampilkan `* minggu-8-sesi-1`, dan `ls` menampilkan `backend frontend sql data handson`.

### 8. Siapkan database

`postgres` adalah superuser database. Di server, ia login lewat user Linux `postgres` (peer authentication), jadi
perintahnya diawali `sudo -u postgres`. File SQL dikirim dengan `<` supaya dibaca oleh user kamu, karena user
`postgres` tidak boleh membuka folder home-mu.

```bash
# di server, dari folder ~/training-lmma
sudo -u postgres createdb training_lmma

sudo -u postgres psql -d training_lmma < sql/00_setup_minggu4.sql
sudo -u postgres psql -d training_lmma < sql/01_dcl_api_user.sql
sudo -u postgres psql -d training_lmma < sql/02_dcl_insert.sql
sudo -u postgres psql -d training_lmma < sql/03_dcl_update_delete.sql
sudo -u postgres psql -d training_lmma < sql/04_index_spasial.sql
sudo -u postgres psql -d training_lmma < sql/06_view_area_ringkasan.sql
sudo -u postgres psql -d training_lmma < sql/06b_view_outlet_generalisasi.sql
sudo -u postgres psql -d training_lmma < sql/08_tabel_layer_upload.sql
```

`01_dcl_api_user.sql` memang menampilkan satu `ERROR: permission denied for table area_layanan`. Itu uji DCL dari
Minggu 4 (api_user dicoba INSERT dan harus ditolak), bukan kegagalan. `05_query_spasial_lain.sql` dilewati karena
isinya hanya contoh query.

Ganti password `api_user` dari skrip (`ganti_password_ini`) dengan password kuat:

```bash
sudo -u postgres psql -d training_lmma -c "ALTER ROLE api_user PASSWORD 'PASSWORD_KUAT_KAMU';"
```

**Cek:**

```bash
sudo -u postgres psql -d training_lmma -c "SELECT count(*) FROM lokasi;"          # 4
sudo -u postgres psql -d training_lmma -c "SELECT postgis_version();"             # 3.4 ...
psql "postgresql://api_user:PASSWORD_KUAT_KAMU@localhost:5432/training_lmma" -c "SELECT count(*) FROM outlet_bandung;"   # 10
```

### 9. Virtual environment dan paket Python

```bash
# di server
cd ~/training-lmma/backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

Memasang GeoPandas bisa makan beberapa menit.

**Cek:** `python -c "import geopandas, fastapi; print('ok')"` mencetak `ok`.

### 10. File `.env` di server

`.env` tidak ikut di GitHub (ada di `.gitignore`), jadi dibuat langsung di server.

```bash
# di server, di folder backend
cp .env.example .env
nano .env                  # ganti PASSWORD dengan PASSWORD_KUAT_KAMU
chmod 600 .env             # hanya pemilik yang boleh membaca
```

**Cek:** `ls -l .env` menampilkan `-rw-------`.

### 11. Jalankan aplikasi dan uji dari server

```bash
# di server, venv aktif, di folder backend
uvicorn main:app --host 127.0.0.1 --port 8000
```

Biarkan berjalan. Buka terminal kedua, `ssh` lagi ke server:

```bash
# di server (terminal kedua)
curl -s http://127.0.0.1:8000/api/lokasi | head -c 200
```

**Cek:** keluar teks JSON yang diawali `{"type":"FeatureCollection"`.

### 12. Lihat aplikasinya dari laptop lewat SSH tunnel

Port 8000 tertutup firewall, jadi tidak bisa dibuka langsung dari internet. SSH tunnel meneruskan port laptop ke server
lewat koneksi SSH yang sudah aman.

```bash
# di laptop (terminal baru), biarkan terbuka
ssh -L 8000:127.0.0.1:8000 ubuntu@IP-SERVER
```

Buka http://localhost:8000/peta.html dan http://localhost:8000/layer.html di browser laptop.

**Cek:**

- Peta dan data tampil, padahal yang menjawab adalah server (lihat log di terminal uvicorn).
- `http://IP-SERVER:8000` dari browser **tidak** bisa dibuka. Itu yang diharapkan: firewall bekerja.

Hentikan uvicorn dengan `Ctrl+C`. Di Sesi 2, aplikasi dijalankan oleh systemd dan dibuka lewat Nginx dan domain.

---

## Troubleshoot Sesi 1

| Pesan | Penyebab | Solusi |
|-------|----------|--------|
| `Permission denied (publickey,password)` saat login pertama | Username atau password salah | Pakai `ubuntu`, bukan `root`; tempel password dari panel; kalau tetap gagal, reset password di panel |
| `Permission denied (publickey)` | Kunci belum terpasang, atau login password sudah dimatikan | Masuk lewat konsol web penyedia VPS, cek `~/.ssh/authorized_keys` |
| `Connection timed out` saat ssh | IP salah, VPS mati, atau `ufw enable` sebelum `allow OpenSSH` | Pakai konsol web penyedia VPS, jalankan `sudo ufw allow OpenSSH` |
| `Peer authentication failed for user "postgres"` | `psql -U postgres` dari user biasa | Pakai `sudo -u postgres psql ...` |
| `could not open file ... Permission denied` | `psql -f` dijalankan sebagai postgres pada file di home | Kirim file dengan `<`, seperti di langkah 8 |
| `password authentication failed for user "api_user"` | Password di `.env` beda dengan `ALTER ROLE` | Samakan keduanya |
| `Killed` saat `pip install` | RAM habis | Tambah swap atau naikkan paket VPS ke 2 GB |

---

## Sesi 2: Aplikasi online dengan systemd, Nginx, domain, dan HTTPS

Prasyarat: Sesi 1 selesai, `curl http://127.0.0.1:8000/api/lokasi` di server sudah menjawab.

### 13. Perbarui kode ke branch Sesi 2

Ini juga latihan alur update: kode berubah di GitHub, server mengambilnya.

```bash
# di server
cd ~/training-lmma
git fetch
git checkout minggu-8-sesi-2
ls deploy
```

**Cek:** `ls deploy` menampilkan `backup.sh  nginx-webgis.conf  update.sh  webgis.service`.

### 14. Jalankan aplikasi dengan systemd

`uvicorn` yang dijalankan manual mati saat terminal ditutup. systemd menjalankannya di latar belakang, menyalakannya
saat server boot, dan menghidupkannya lagi kalau mati.

```bash
# di server, dari ~/training-lmma
sudo cp deploy/webgis.service /etc/systemd/system/webgis.service
sudo systemctl daemon-reload
sudo systemctl enable --now webgis
sudo systemctl status webgis
```

**Cek:**

- Status `active (running)`.
- `curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8000/api/lokasi` mencetak `200`.
- Uji ketahanan: `sudo systemctl kill webgis`, tunggu 5 detik, `sudo systemctl status webgis` kembali `active (running)`.

Log aplikasi (pengganti layar terminal uvicorn):

```bash
sudo journalctl -u webgis -f        # Ctrl+C untuk berhenti
```

### 15. Pasang Nginx di depan aplikasi

```bash
# di server
sudo apt install -y nginx
sudo cp deploy/nginx-webgis.conf /etc/nginx/sites-available/webgis
sudo sed -i "s/server_name .*/server_name IP-SERVER;/" /etc/nginx/sites-available/webgis   # sementara pakai IP
sudo ln -s /etc/nginx/sites-available/webgis /etc/nginx/sites-enabled/webgis
sudo rm /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
sudo ufw allow 'Nginx Full'          # port 80 dan 443
```

**Cek:**

- `sudo nginx -t` mencetak `syntax is ok` dan `test is successful`.
- Browser laptop: `http://IP-SERVER/peta.html` tampil, tanpa SSH tunnel.
- `http://IP-SERVER:8000` tetap tidak bisa dibuka (port 8000 tidak dibuka di firewall).

### 16. Uji batas upload lewat Nginx

Unggah `data/upload_contoh/taman_bandung.geojson` di `http://IP-SERVER/layer.html`: harus `201`.

Lalu coba kesalahan yang sering terjadi. Hapus baris `client_max_body_size 12M;` sementara:

```bash
sudo nano /etc/nginx/sites-available/webgis     # beri tanda # di depan client_max_body_size
sudo nginx -t && sudo systemctl reload nginx
```

Buat file GeoJSON valid sekitar 2 MB di laptop, lalu unggah:

```bash
# di laptop, di folder data/upload_salah
python -c "import json,random; f=[{'type':'Feature','properties':{'nama':'t%d'%i,'ket':'x'*300},'geometry':{'type':'Point','coordinates':[107.6+random.random()/10,-6.9+random.random()/10]}} for i in range(4000)]; open('sedang_2mb.geojson','w').write(json.dumps({'type':'FeatureCollection','features':f}))"
```

**Cek:**

- Panel status: `Gagal (413): File terlalu besar untuk server (413 Request Entity Too Large)`. Pesan ini datang dari Nginx,
  bukan dari FastAPI. Tanpa fungsi `bacaJson` di `layer.js`, pesannya menjadi `Unexpected token '<' ... is not valid JSON`.
- `sudo tail -n 3 /var/log/nginx/webgis.error.log` berisi `client intended to send too large body`.

Kembalikan `client_max_body_size 12M;`, `nginx -t`, `reload`, lalu unggah lagi: `201`.

### 17. Arahkan domain ke server

Di panel DNS tempat domain dibeli, tambahkan record:

| Type | Name / Host | Value | TTL |
|------|-------------|-------|-----|
| A | `webgis` (atau `@` untuk domain utama) | `IP-SERVER` | 300 atau Auto |

```bash
# di laptop (perlu beberapa menit sampai beberapa jam)
nslookup DOMAIN_KAMU
```

**Cek:** `nslookup` menampilkan `Address: IP-SERVER`.

Lalu ganti `server_name` di Nginx:

```bash
# di server
sudo sed -i "s/server_name .*/server_name DOMAIN_KAMU;/" /etc/nginx/sites-available/webgis
sudo nginx -t && sudo systemctl reload nginx
```

**Cek:** `http://DOMAIN_KAMU/peta.html` tampil.

### 18. HTTPS dengan Let's Encrypt

```bash
# di server
sudo apt install -y certbot python3-certbot-nginx
sudo certbot --nginx -d DOMAIN_KAMU
```

Isi email, setujui syarat, lalu certbot mengubah konfigurasi Nginx sendiri (menambah blok 443 dan redirect dari 80).

```bash
sudo certbot renew --dry-run          # uji perpanjangan otomatis
systemctl list-timers | grep certbot  # jadwal perpanjangan
```

**Cek:**

- `https://DOMAIN_KAMU/peta.html` tampil dengan ikon gembok.
- `http://DOMAIN_KAMU` otomatis pindah ke `https://`.
- `renew --dry-run` diakhiri `Congratulations, all simulated renewals succeeded`.

### 19. Update aplikasi dan backup database

```bash
# di server, dari ~/training-lmma
bash deploy/update.sh      # git pull, pip install, restart, cek 200
bash deploy/backup.sh      # pg_dump ke ~/backup, simpan 7 file terakhir
```

**Cek:** `update.sh` diakhiri `OK: aplikasi menjawab`, dan `ls ~/backup` berisi satu file `.dump`.

Memulihkan backup ke database baru (untuk latihan, jangan timpa database utama):

```bash
sudo -u postgres createdb training_lmma_uji
sudo -u postgres pg_restore -d training_lmma_uji < ~/backup/NAMA_FILE.dump
sudo -u postgres psql -d training_lmma_uji -c "SELECT count(*) FROM layer_upload;"
sudo -u postgres dropdb training_lmma_uji
```

Simpan salinan di luar server (jalankan **di laptop**, memakai SSH key yang sama):

```bash
scp ubuntu@IP-SERVER:~/backup/*.dump .
```

### 20. Baca log saat ada masalah

| Yang dicari | Perintah |
|-------------|----------|
| Error Python, password database salah | `sudo journalctl -u webgis -n 50` |
| Request yang masuk ke Nginx | `sudo tail -f /var/log/nginx/webgis.access.log` |
| 502, 413, gagal ke upstream | `sudo tail -n 20 /var/log/nginx/webgis.error.log` |
| Disk penuh? | `df -h` |
| RAM habis? | `free -h` |

---

## Troubleshoot Sesi 2

| Gejala | Penyebab | Solusi |
|--------|----------|--------|
| `502 Bad Gateway` | uvicorn mati (error log: `connect() failed (111: Connection refused)`) | `sudo journalctl -u webgis -n 50`, perbaiki, `sudo systemctl restart webgis` |
| `500 Internal Server Error` di `/api/...` | Biasanya `password authentication failed for user "api_user"` | Samakan `.env` dengan `ALTER ROLE`, lalu restart |
| `413` saat upload 1 sampai 10 MB | `client_max_body_size` lupa ditulis | Tambahkan `client_max_body_size 12M;`, `nginx -t`, reload |
| Halaman `Welcome to nginx!` | Situs `default` masih aktif | `sudo rm /etc/nginx/sites-enabled/default`, reload |
| `nginx -t` gagal | Salah ketik, biasanya `;` atau `}` | Baca baris yang disebut di pesan error |
| Browser tidak bisa membuka `http://IP-SERVER` | Port 80 belum dibuka | `sudo ufw allow 'Nginx Full'` |
| `nslookup` belum menampilkan IP | DNS belum menyebar | Tunggu, cek ejaan record A |
| certbot gagal `Timeout during connect` / `NXDOMAIN` | Domain belum mengarah ke server, atau port 80 tertutup | Pastikan langkah 17 dan `ufw` beres, ulangi certbot |
| `status=203/EXEC` di systemd | Path `ExecStart` salah (user server bukan `ubuntu`, tetapi file service belum diganti) | `sudo nano /etc/systemd/system/webgis.service`, `daemon-reload`, restart |
