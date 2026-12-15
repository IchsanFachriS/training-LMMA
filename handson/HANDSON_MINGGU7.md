# Hands-on Minggu 7: Upload Data Spasial

Tujuan Sesi 1: unggah GeoJSON dan Shapefile lewat Swagger, simpan ke PostGIS sebagai layer, dan pastikan file salah ditolak.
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

Sesi 2 (halaman layer.html: form, peta, daftar, hapus) ada di branch `minggu-7-sesi-2`.

---

## Latihan mandiri

Pilih satu, kerjakan di branch kamu sendiri.

1. **Ganti nama layer.** Tambahkan `PATCH /api/layer/{id}` yang hanya mengubah kolom `nama`. Hak apa yang perlu ditambahkan ke `api_user`, dan di file SQL mana kamu menuliskannya?
2. **Batas fitur.** Turunkan `MAKS_FITUR` jadi 3, lalu unggah `taman_bandung.geojson` dan `umkm_bandung_utm.zip`. Layer mana yang ditolak, dan dengan status berapa?

## Checklist akhir

- [ ] Tabel `layer_upload` dan `fitur_upload` ada
- [ ] Upload GeoJSON dan Shapefile UTM berhasil, koordinat jadi derajat
- [ ] Tiga file salah plus file 11 MB ditolak dengan status yang benar
- [ ] Database hanya berisi 2 layer
