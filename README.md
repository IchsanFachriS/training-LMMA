# WebGIS LMMA Indonesia: Kode Latihan Training

Kode latihan training WebGIS (backend Python + FastAPI, database PostgreSQL/PostGIS, frontend HTML/CSS/JavaScript + Leaflet).
Alur dasarnya: **Frontend -> Backend (API) -> Database -> Backend -> Frontend**.
Setiap sesi punya branch sendiri (`minggu-4-sesi-1` ... `minggu-6-sesi-2`); branch ini berisi kode sampai Minggu 6 Sesi 2.

## Struktur

```
.
├── backend/
│   ├── main.py              # semua endpoint API + menyajikan folder frontend
│   ├── db.py                # koneksi PostgreSQL (membaca DATABASE_URL dari .env)
│   ├── tiles.py             # Minggu 6 Sesi 2: raster tile outlet (/tiles/...)
│   ├── requirements.txt
│   ├── .env.example         # salin menjadi .env
│   └── data/lokasi.geojson  # data Minggu 1 (arsip, tidak dipakai lagi sejak Minggu 4)
├── sql/                     # dijalankan berurutan sesuai nomor (lihat tabel di bawah)
├── data/                    # data latihan: lokasi_baru.json, lokasi_salah.json, uji_radius.csv
└── frontend/
    ├── index.html, app.js, style.css   # peta lokasi + form CRUD + panel request (Minggu 1 sampai 5)
    ├── peta.html, peta.js, peta.css    # peta tematik, filter, bbox, KNN (Minggu 6)
    └── peta_tile.html, peta_tile.js    # perbandingan GeoJSON asli, digeneralisasi, raster tile (Minggu 6 Sesi 2)
```

## Cara menjalankan

Butuh Python 3.10 atau lebih baru dan PostgreSQL dengan ekstensi PostGIS.

```bash
# 1. Database (jalankan sebagai postgres; urutan file di bawah)
createdb training_lmma
psql -d training_lmma -f sql/00_setup_minggu4.sql

# 2. Backend
cd backend
python -m venv venv
venv\Scripts\activate          # Windows
# source venv/bin/activate     # macOS / Linux
pip install -r requirements.txt
cp .env.example .env          # isi password api_user
uvicorn main:app --reload
```

Lalu buka **http://localhost:8000** (peta lokasi) atau **http://localhost:8000/peta.html** (peta tematik).
Dokumentasi API otomatis: http://localhost:8000/docs

## File SQL

Jalankan sebagai `postgres` di database `training_lmma`, sesuai urutan sesi.

| File | Sesi | Isi |
|------|------|-----|
| `00_setup_minggu4.sql` | Minggu 4 | tabel `lokasi`, `outlet_bandung`, `area_layanan` + data awal (menghapus tabel lama bila ada) |
| `01_dcl_api_user.sql` | Minggu 4 Sesi 2 | user `api_user`, hanya SELECT |
| `02_dcl_insert.sql` | Minggu 5 Sesi 1 | hak INSERT + sequence |
| `03_dcl_update_delete.sql` | Minggu 5 Sesi 1 | hak UPDATE, DELETE + tabel latihan `kunjungan_demo` |
| `04_index_spasial.sql` | Minggu 5 Sesi 2 | index GiST `geom::geography` + uji SQL |
| `05_query_spasial_lain.sql` | Minggu 5 Sesi 2 | contoh query spasial lain (bahan latihan) |
| `06_view_area_ringkasan.sql` | Minggu 6 Sesi 1 | VIEW `v_area_ringkasan` + GRANT SELECT |
| `06b_view_outlet_generalisasi.sql` | Minggu 6 Sesi 2 | VIEW `v_outlet_umum` (koordinat digeneralisasi) |

## Ringkasan endpoint

| Method | URL | Sesi |
|--------|-----|------|
| GET | `/api/lokasi`, `/api/lokasi?jenis=` | Minggu 1, 4 |
| GET | `/api/lokasi/{id}` | Minggu 1 |
| POST / PUT / DELETE | `/api/lokasi`, `/api/lokasi/{id}` | Minggu 5 Sesi 1 |
| GET | `/api/lokasi/terdekat?lng=&lat=&radius_m=` | Minggu 5 Sesi 2 |
| GET | `/api/outlet.geojson` (`?kategori=`, `?bbox=`) | Minggu 4, 6 Sesi 2 |
| GET | `/api/area-layanan.geojson` | Minggu 6 Sesi 1 |
| GET | `/api/outlet/terdekat?lng=&lat=&n=` | Minggu 6 Sesi 2 |
| GET | `/api/outlet-umum.geojson` | Minggu 6 Sesi 2 |
| GET | `/tiles/outlet/{z}/{x}/{y}.png` | Minggu 6 Sesi 2 |

Detail tiap endpoint ada di bagian per sesi di bawah.

## Minggu 1: frontend dan backend sederhana

Contoh paling sederhana alur frontend -> backend -> data. Saat itu data masih file `lokasi.geojson` dan hasil POST
disimpan di memori (hilang saat server dimatikan). Mulai Minggu 4 data dibaca dari database.

Contoh body POST (coba di Thunder Client):

```json
{ "nama": "Gudang Timur", "jenis": "gudang", "lng": 107.63, "lat": -6.91 }
```

Yang bisa diamati di `index.html`:

1. Buka DevTools (F12) -> tab **Network** -> reload. Ada request `GET /api/lokasi` dengan status 200.
2. Klik nama lokasi di panel kanan -> request `GET /api/lokasi/{id}`, peta zoom ke lokasi itu.
3. Klik tombol **Coba GET /api/lokasi/999** -> status 404.
4. Panel kanan selalu menampilkan method, URL, status, waktu, dan body response terakhir.

## Minggu 4 Sesi 1: query parameter

`GET /api/lokasi` menerima query parameter `jenis` yang opsional:

- `/api/lokasi` -> semua fitur (5)
- `/api/lokasi?jenis=gudang` -> hanya fitur dengan jenis `gudang`
- `/api/lokasi/abc` -> 422, karena `{id}` harus angka (path parameter)

Coba semuanya di Swagger: http://localhost:8000/docs

## Minggu 4 Sesi 2: PostgreSQL/PostGIS + user `api_user`

`/api/lokasi` kini dibaca dari database, bentuk response tetap FeatureCollection sehingga frontend Minggu 1 tidak berubah.
POST dinonaktifkan sementara dan kembali di Minggu 5 (butuh hak tulis).

```bash
# 1. Siapkan DB (sebagai postgres)
createdb training_lmma
psql -d training_lmma -f sql/00_setup_minggu4.sql
psql -d training_lmma -f sql/01_dcl_api_user.sql     # buat api_user, hanya SELECT

# 2. Backend
cd backend
pip install -r requirements.txt
cp .env.example .env        # isi password api_user
uvicorn main:app --reload
```

Endpoint: `/api/lokasi`, `/api/lokasi?jenis=gudang`, `/api/lokasi/{id}`, `/api/outlet.geojson`.
Aplikasi memakai `api_user` (least privilege), bukan `postgres`.

## Minggu 5 Sesi 1: CRUD lokasi (POST, PUT, DELETE)

### Bagian A: menambah data (POST + INSERT)

`POST /api/lokasi` menyimpan lokasi baru ke database (permanen, tidak hilang saat server mati).

```bash
# Sebagai postgres di database training_lmma
psql -d training_lmma -f sql/02_dcl_insert.sql   # GRANT INSERT + hak sequence untuk api_user
```

Body JSON dicek otomatis oleh Pydantic (class `LokasiIn`): `nama` wajib, `jenis` hanya `kantor|gudang|outlet`,
`kapasitas` >= 0, `lng` -180..180, `lat` -90..90. Body yang salah menghasilkan **422** sebelum menyentuh database.

| Method | URL | Hasil |
|--------|-----|-------|
| POST | `/api/lokasi` | 201 + Feature baru, 422 jika body salah, 500 jika api_user belum diberi hak |

Data latihan: `data/lokasi_baru.json` (5 lokasi valid) dan `data/lokasi_salah.json` (5 body yang harus ditolak 422).
Frontend: klik peta untuk mengisi koordinat di form, lalu kirim.

### Bagian B: mengubah dan menghapus data (PUT, DELETE)

```bash
psql -d training_lmma -f sql/03_dcl_update_delete.sql   # GRANT UPDATE, DELETE + tabel latihan kunjungan_demo
```

| Method | URL | Hasil |
|--------|-----|-------|
| PUT | `/api/lokasi/{id}` | 200 + Feature setelah diubah, 404 jika id tidak ada, 422 jika body salah |
| DELETE | `/api/lokasi/{id}` | 204 tanpa body, 404 jika id tidak ada, 409 jika masih dipakai tabel lain |

Response `GET /api/lokasi` kini menyertakan `kapasitas` di `properties` (dibutuhkan form Ubah, karena PUT mengganti semua field).
Lokasi dengan `id = 1` sengaja punya data di `kunjungan_demo`, jadi `DELETE /api/lokasi/1` menghasilkan 409.

## Minggu 5 Sesi 2: query spasial radius

`GET /api/lokasi/terdekat?lng=107.6098&lat=-6.9147&radius_m=2000` mengembalikan lokasi dalam radius (meter),
diurutkan dari yang terdekat, dengan `properties.jarak_m`. Opsional: `&jenis=gudang`.

```bash
psql -d training_lmma -f sql/04_index_spasial.sql   # index GiST pada geom::geography + uji SQL
```

| Method | URL | Hasil |
|--------|-----|-------|
| GET | `/api/lokasi/terdekat?lng=&lat=&radius_m=` | 200 + FeatureCollection (bisa kosong), 422 jika parameter salah |

Hal penting:

- Fungsi radius ditulis **sebelum** `/api/lokasi/{lokasi_id}`. Kalau sesudahnya, `terdekat` dibaca sebagai id dan hasilnya 422.
- `ST_DWithin` pada `geography` memakai **meter**. Pada `geometry` SRID 4326 satuannya derajat.
- Indexnya harus pada ekspresi yang sama dengan query: `GIST ((geom::geography))`.
- Query radius hanya membaca, jadi `api_user` tidak butuh hak baru.

Data latihan: `data/uji_radius.csv` (7 titik uji beserta hasil yang diharapkan).
Syarat hasilnya cocok: tabel `lokasi` berisi 4 data awal + 5 data dari `data/lokasi_baru.json`.
Frontend: centang "Mode radius", lalu klik peta.

## Minggu 6 Sesi 1: peta tematik (style, popup, legenda)

```bash
psql -d training_lmma -f sql/06_view_area_ringkasan.sql   # VIEW v_area_ringkasan + GRANT SELECT
```

| Method | URL | Hasil |
|--------|-----|-------|
| GET | `/api/area-layanan.geojson` | 200 + FeatureCollection polygon area, properties berisi `jumlah_outlet`, `total_omzet_jt`, `capaian_pct` |

Buka **http://localhost:8000/peta.html**:

- Area layanan diwarnai menurut capaian target (choropleth): kurang dari 60%, 60 sampai 79%, 80% ke atas.
- Outlet: warna menurut kategori, ukuran menurut omzet.
- Layer control untuk ganti peta dasar dan menyalakan/mematikan layer, legenda di kanan bawah.
- Klik nama area di panel untuk zoom dan membuka popup.

Aturan warna ditulis sekali (`warnaCapaian`, `WARNA_KATEGORI`) lalu dipakai oleh layer dan legenda, supaya keduanya tidak pernah berbeda.

## Minggu 6 Sesi 2: peta yang berbicara dengan API

Tidak ada SQL baru. Dua endpoint outlet ditambah:

| Method | URL | Hasil |
|--------|-----|-------|
| GET | `/api/outlet.geojson?kategori=kafe` | hanya kategori itu; 422 jika bukan `retail`/`kafe` |
| GET | `/api/outlet.geojson?bbox=107.58,-6.95,107.64,-6.88` | hanya outlet di kotak layar (bujur dulu); 422 jika formatnya salah |
| GET | `/api/outlet/terdekat?lng=&lat=&n=3` | n outlet terdekat (KNN, `n` 1 sampai 10), tiap fitur punya `urutan` dan `jarak_m` |

Di `peta.html`:

- **Filter kategori**: pilihan di panel menjadi query parameter, lalu peta digambar ulang dari response.
- **Hanya muat yang tampil di layar**: saat peta digeser/di-zoom, frontend mengirim `bbox` dari `map.getBounds().toBBoxString()`. Request dikirim 300 ms setelah gerakan terakhir (debounce).
- **Outlet terdekat**: centang lalu klik peta. Garis putus-putus ke n outlet terdekat, daftar jarak di panel.
- Panel **Request terakhir** menampilkan URL dan status setiap request.

Catatan teknis:

- Klik di atas polygon yang punya popup tidak sampai ke event `click` milik peta, jadi pencarian memakai `preclick`.
- GeoJSON menyimpan `[lng, lat]`, Leaflet memakai `(lat, lng)`. Tertukar = titik nyasar atau hasil bbox kosong.
- Hasil uji KNN dari (107.6098, -6.9147), n=3: Outlet Riau 1482 m, Outlet Pasteur 3034 m, Outlet Dago 3310 m.

### Melindungi koordinat: generalisasi

Koordinat di response GeoJSON bisa dibaca siapa pun lewat DevTools (tab Network). Enkripsi di sisi klien tidak
menyelesaikannya, karena peta butuh koordinat asli dan kuncinya ikut terkirim ke browser. Yang melindungi adalah
**tidak mengirim koordinat presisi sama sekali**. Cara yang dikerjakan di kelas adalah generalisasi:

**Generalisasi (dikerjakan peserta).** (Jika `00_setup_minggu4.sql` dijalankan ulang, VIEW ikut terhapus: jalankan lagi `06` lalu `06b`.) Jalankan `sql/06b_view_outlet_generalisasi.sql` sebagai postgres. VIEW
   `v_outlet_umum` membulatkan titik ke grid 0.001 derajat (sekitar 110 m) dengan `ST_SnapToGrid`.
   Endpoint `GET /api/outlet-umum.geojson` membaca view itu. Bentuk response sama dengan `/api/outlet.geojson`,
   hanya koordinatnya yang digeneralisasi. Mengubah 0.001 menjadi 0.0001 mempertajam hasil (sekitar 11 m).
Bandingkan versi asli dan digeneralisasi di `peta_umum.html`.

<<<<<<<<< Temporary merge branch 1
Batas raster tile: tidak ada popup atau klik langsung karena yang tampil hanya gambar, beban menggambar ada di
server, dan orang masih bisa memperkirakan lokasi dari gambar (hanya sampai tingkat piksel pada zoom itu).
Versi yang lebih lengkap (GeoServer/WMS, cache tile, login di depan tile) dibahas di Minggu 9 saat deployment.
=========
Cara lain hanya dibahas sebagai konsep, tanpa kode:

- **Raster tile:** server menggambar titik menjadi gambar PNG, jadi browser tidak menerima koordinat. Popup dan klik
  tidak langsung tersedia, dan beban menggambar ada di server.
- **Vector tile (MVT):** server mengirim geometri yang dibulatkan ke grid tile. Cepat untuk data besar dan popup tetap
  bisa, tetapi koordinatnya masih bisa dibaca, jadi bukan cara menyembunyikan koordinat.

Versi lengkap (GeoServer/WMS, cache tile, login di depan layanan) dibahas di Minggu 9 saat deployment.

## Yang bisa diamati

1. Buka DevTools (F12) → tab **Network** → reload. Ada request `GET /api/lokasi` dengan status 200.
2. Klik nama lokasi di panel kanan → request `GET /api/lokasi/{id}`, peta zoom ke lokasi itu.
3. Klik tombol **Coba GET /api/lokasi/999** → status 404.
4. Panel kanan selalu menampilkan method, URL, status, waktu, dan body response terakhir.

## Batasan

Contoh ini sengaja dibuat minimal untuk Minggu 1. Database, routing FastAPI yang lebih lengkap,
validasi, CORS, dan deployment dibahas di minggu-minggu berikutnya.

## Minggu 7: upload data spasial (GeoJSON dan Shapefile)

Pengguna mengunggah file lewat form, backend membacanya dengan GeoPandas, mengubah koordinatnya ke EPSG:4326, lalu
menyimpannya ke PostGIS sebagai layer baru yang langsung tampil di peta.

**Persiapan.** Jalankan `sql/08_tabel_layer_upload.sql` sebagai postgres (membuat tabel `layer_upload` dan
`fitur_upload`, lalu memberi hak ke `api_user`). Lalu pasang paket baru: `pip install -r requirements.txt`
(menambah `geopandas` dan `python-multipart`).

**Endpoint** (kode di `backend/layer.py`):

| Method | URL | Fungsi |
|--------|-----|--------|
| POST | `/api/layer/upload` | Form `nama` + `file` (.geojson, .json, .zip). 201 jika berhasil |
| GET | `/api/layer` | Daftar layer, terbaru di atas |
| GET | `/api/layer/{id}.geojson` | Isi satu layer. 404 jika tidak ada |
| DELETE | `/api/layer/{id}` | Hapus layer beserta fiturnya. 404 jika tidak ada |

**Aturan validasi upload:**

| Kondisi | Status |
|---------|--------|
| Ekstensi bukan .geojson / .json / .zip | 415 |
| Ukuran file lebih dari 10 MB (isi zip setelah diekstrak lebih dari 50 MB) | 413 |
| Isi file rusak, zip tidak valid, zip tanpa .shp, path zip tidak aman | 422 |
| CRS tidak terbaca (Shapefile tanpa .prj) | 422 |
| Tidak ada fitur, atau lebih dari 5000 fitur | 422 |
| Field `nama` kosong | 422 |

**Alur di server:** cek ekstensi, baca file (dibatasi ukuran), buat GeoDataFrame, cek CRS dan isi, `to_crs(4326)`,
lalu dua INSERT dalam satu transaksi (layer, lalu semua fiturnya). Gagal di tengah berarti tidak ada yang tersimpan.

**Halaman `frontend/layer.html`:** form upload, daftar layer (centang untuk tampil, tombol hapus), popup atribut.
Pemeriksaan ekstensi dan ukuran juga dilakukan di browser agar pesannya cepat, tetapi server tetap memeriksa ulang.
Nama layer dan atribut selalu masuk HTML lewat `esc()`.

**Data contoh** (`data/upload_contoh/`): `taman_bandung.geojson` (poligon), `jalan_utama.geojson` (garis),
`umkm_bandung_utm.zip` (Shapefile titik dalam EPSG:32748, jadi harus diubah ke 4326).
**Data yang harus ditolak** (`data/upload_salah/`): `bukan_spasial.txt` (415), `rusak.geojson` (422),
`tanpa_prj.zip` (422).

**Yang bisa diamati:**

1. Unggah `umkm_bandung_utm.zip`: daftar menampilkan `EPSG:32748`, tetapi titiknya tampil di Bandung (sudah diubah ke 4326).
2. Di DevTools tab Network, lihat request `POST /api/layer/upload`: Content-Type `multipart/form-data` dengan boundary.
3. Unggah tiap file di `upload_salah/` dan baca pesan errornya.
4. Hapus layer, lalu cek di pgAdmin: baris di `fitur_upload` ikut hilang.
>>>>>>>>> Temporary merge branch 2
