# Hands-on Minggu 7: Upload Data Spasial

Tujuan: unggah GeoJSON dan Shapefile lewat form, simpan ke PostGIS sebagai layer, tampilkan di peta, lalu kelola daftarnya.
Kerjakan berurutan. Setiap bagian punya **Cek** supaya kamu tahu langkah itu sudah benar sebelum lanjut.

Prasyarat: database `training_lmma` dan user `api_user` dari Minggu 4 sampai 6 sudah ada, dan `backend/.env` sudah terisi.

---

## Sesi 1: Backend upload

### 1. Siapkan tabel (sebagai postgres)

```bash
psql -U postgres -d training_lmma -f sql/08_tabel_layer_upload.sql
```

**Cek:** baris terakhir menampilkan `layer_upload | 0` dan `fitur_upload | 0`.

Pertanyaan: kenapa hak `DELETE` hanya diberikan di `layer_upload`, tidak di `fitur_upload`?

### 2. Pasang paket baru dan jalankan server

```bash
cd backend
venv\Scripts\activate          # Windows
# source venv/bin/activate     # macOS / Linux
pip install -r requirements.txt
uvicorn main:app --reload
```

**Cek:** buka http://localhost:8000/docs. Ada grup **layer** dengan 4 endpoint.

### 3. Unggah file GeoJSON lewat Swagger

1. Buka `POST /api/layer/upload`, klik **Try it out**.
2. Isi `nama` = `Taman Bandung`, pilih `data/upload_contoh/taman_bandung.geojson`, klik **Execute**.

**Cek:** status `201`, dan body berisi `"tipe_geom": "Polygon"`, `"jumlah_fitur": 3`, `"epsg_asal": 4326`.

### 4. Unggah Shapefile dalam UTM

Ulangi langkah 3 dengan `nama` = `UMKM Bandung` dan file `data/upload_contoh/umkm_bandung_utm.zip`.

**Cek:** `"jumlah_fitur": 4` dan `"epsg_asal": 32748`. Koordinat asli file ini bukan derajat, tetapi server mengubahnya ke EPSG:4326.
Buktikan di pgAdmin atau psql:

```sql
SELECT properti->>'nama' AS nama, ST_X(geom) AS lng, ST_Y(geom) AS lat
FROM fitur_upload
WHERE layer_id = (SELECT max(id) FROM layer_upload);
```

Nilai `lng` sekitar 107.6 dan `lat` sekitar -6.9 (Bandung). Kalau angkanya ratusan ribu, konversi koordinat tidak berjalan.

### 5. Uji file yang harus ditolak

Unggah setiap file di bawah ini, lalu catat status dan pesannya. File untuk uji 413 belum ada di folder, jadi dibuat sendiri dulu (perintahnya di bawah tabel).

| File | Status yang diharapkan | Alasan |
|------|------------------------|--------|
| `data/upload_salah/bukan_spasial.txt` | 415 | Ekstensi tidak didukung |
| `data/upload_salah/rusak.geojson` | 422 | Isi tidak bisa dibaca sebagai GeoJSON |
| `data/upload_salah/tanpa_prj.zip` | 422 | Shapefile tanpa `.prj`, CRS tidak diketahui |
| `besar.geojson` (buat sendiri, langkah di bawah) | 413 | Lebih dari 10 MB |
| `taman_bandung.geojson` dengan `nama` dikosongkan | 422 | Field `nama` wajib diisi |

Membuat file 11 MB untuk uji 413 (jalankan di folder `data/upload_salah/`, hapus setelah selesai):

```bash
python -c "open('besar.geojson','w').write(' ' * 11 * 1024 * 1024)"
```

**Cek:** database tetap hanya berisi 2 layer. Jalankan:

```sql
SELECT id, nama, tipe_geom, jumlah_fitur, epsg_asal FROM layer_upload ORDER BY id;
```

Kalau ada layer dari file yang seharusnya ditolak, berarti ada validasi yang terlewat.

### 6. Baca alurnya di kode

Buka `backend/layer.py` dan cocokkan dengan urutan di slide: cek ekstensi, baca file dengan batas ukuran, baca GeoDataFrame, cek CRS, `to_crs(4326)`, lalu dua INSERT dalam satu koneksi.
Tuliskan jawabanmu:

1. Di baris mana status `415` dikirim, dan di baris mana `413`?
2. Kenapa file dibaca per 1 MB, bukan sekaligus?
3. Apa yang terjadi pada tabel kalau INSERT fitur gagal setelah INSERT layer berhasil?

---

## Sesi 2: Frontend upload, daftar, dan hapus

### 7. Buka halaman upload

Server masih jalan? Buka http://localhost:8000/layer.html.

**Cek:** daftar menampilkan 2 layer dari Sesi 1 (`Taman Bandung` dan `UMKM Bandung`), keduanya belum tercentang.

### 8. Tampilkan layer di peta

1. Centang `UMKM Bandung`.
2. Klik salah satu titik, lihat popup atributnya.
3. Centang `Taman Bandung`, lalu hilangkan centangnya lagi.

**Cek:** titik UMKM muncul di Bandung, bukan di tengah laut. Tiap layer punya warna sendiri yang sama dengan kotak warna di daftar.

### 9. Unggah lewat form

1. Isi `Nama layer` = `Jalan Utama`, pilih `jalan_utama.geojson`, klik **Unggah**.
2. Buka DevTools (F12), tab **Network**, cari request `upload`.

**Cek:**
- Layer baru langsung tampil di peta dan tercentang di daftar.
- Request `POST /api/layer/upload` berstatus `201`, dengan `Content-Type: multipart/form-data; boundary=...`.
- Di kode `layer.js`, tidak ada baris yang mengisi header `Content-Type` sendiri. Coba jelaskan kenapa itu sengaja.

### 10. Lihat pesan error di halaman

Unggah `bukan_spasial.txt`, lalu `rusak.geojson`, lalu `tanpa_prj.zip` lewat form.

**Cek:**
- `bukan_spasial.txt` ditolak langsung oleh browser tanpa ada request ke server (lihat tab Network).
- `rusak.geojson` dan `tanpa_prj.zip` sampai ke server, dan pesan `Gagal (422): ...` muncul di panel.
- Daftar layer tidak bertambah.

Pertanyaan: kalau browser sudah memeriksa ekstensi, kenapa server tetap memeriksanya lagi?

### 11. Hapus layer dan buktikan fiturnya ikut hilang

Sebelum menghapus, catat jumlah fitur per layer:

```sql
SELECT layer_id, count(*) FROM fitur_upload GROUP BY layer_id ORDER BY layer_id;
```

1. Klik **Hapus** pada layer `Jalan Utama`, lalu **OK** di dialog konfirmasi.
2. Jalankan query di atas lagi.

**Cek:**
- Layer hilang dari daftar dan dari peta tanpa memuat ulang halaman.
- Baris `layer_id` milik `Jalan Utama` tidak ada lagi di `fitur_upload`, padahal tidak ada perintah `DELETE` ke tabel itu. Itu kerja `ON DELETE CASCADE`.
- Di Swagger, `DELETE /api/layer/9999` mengembalikan `404`.

### 12. Uji keamanan popup

Buat file `data/xss.geojson` berikut, lalu unggah dengan nama bebas dan klik titiknya:

```json
{"type":"FeatureCollection","features":[{"type":"Feature",
 "properties":{"nama":"<img src=x onerror=alert('xss')>"},
 "geometry":{"type":"Point","coordinates":[107.61,-6.91]}}]}
```

**Cek:** popup menampilkan teks `<img src=x ...>` apa adanya, tidak ada kotak `alert`. Di `layer.js`, temukan fungsi yang mencegahnya. Hapus layernya setelah selesai.

---

## Latihan mandiri

Pilih satu, kerjakan di branch kamu sendiri.

1. **Zoom ke layer.** Tambahkan tombol kecil di tiap baris daftar yang memanggil `map.fitBounds` ke layer itu.
2. **Ganti nama layer.** Tambahkan `PATCH /api/layer/{id}` yang hanya mengubah kolom `nama`. Hak apa yang perlu ditambahkan ke `api_user`, dan di file SQL mana kamu menuliskannya?
3. **Batas fitur.** Turunkan `MAKS_FITUR` jadi 3, lalu unggah `taman_bandung.geojson` dan `umkm_bandung_utm.zip`. Layer mana yang ditolak, dan dengan status berapa?

## Checklist akhir

- [ ] Tabel `layer_upload` dan `fitur_upload` ada
- [ ] Upload GeoJSON dan Shapefile UTM berhasil, titik UMKM tampil di Bandung
- [ ] Tiga file salah plus file 11 MB ditolak dengan status yang benar
- [ ] Layer baru langsung tampil, daftar dan hapus berfungsi
- [ ] Setelah hapus, fitur di `fitur_upload` ikut hilang
- [ ] Popup aman terhadap `<img onerror>`
