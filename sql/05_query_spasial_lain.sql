-- =====================================================================
-- MINGGU 5 SESI 2 (materi tambahan): query spasial selain radius
-- Jalankan di database training_lmma sebagai postgres (pgAdmin/psql).
-- Data: tabel outlet_bandung dan area_layanan dari sql/00_setup_minggu4.sql.
-- Semua query hanya membaca (SELECT); tidak ada data yang berubah.
-- Tidak dipraktikkan di kelas; dipakai sebagai contoh dan bahan latihan mandiri.
-- Hasil yang diharapkan ditulis di komentar "-- hasil:" di bawah tiap query.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Titik di dalam poligon: ST_Within
--    "Outlet mana saja yang berada di area layanan Bandung Utara?"
--    Endpoint: GET /api/outlet?area=Bandung Utara
-- ---------------------------------------------------------------------
SELECT o.id, o.nama
FROM outlet_bandung o
JOIN area_layanan a ON ST_Within(o.geom, a.geom)
WHERE a.nama = 'Bandung Utara'
ORDER BY o.id;
-- hasil: Outlet Dago (1), Outlet Pasteur (4), Outlet Setiabudi (8)


-- ---------------------------------------------------------------------
-- 2. Tetangga terdekat (KNN): operator <->
--    "5 outlet terdekat dari satu titik", berapa pun jaraknya.
--    Beda dengan radius: radius bisa kosong, KNN selalu mengembalikan n baris.
--    Endpoint: GET /api/outlet/terdekat?lng=107.6098&lat=-6.9147&n=5
--    <-> hanya untuk MENGURUTKAN (satuan derajat, memakai index GiST idx_outlet_geom).
--    Jarak dalam meter tetap dihitung dengan ST_Distance pada geography.
-- ---------------------------------------------------------------------
WITH titik AS (
  SELECT ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326) AS g
)
SELECT o.id, o.nama,
       ROUND(ST_Distance(o.geom::geography, titik.g::geography)) AS jarak_m
FROM outlet_bandung o, titik
ORDER BY o.geom <-> titik.g
LIMIT 5;
-- hasil (jarak_m): Outlet Riau 1482, Outlet Pasteur 3034, Outlet Dago 3310,
--                  Outlet Kiaracondong 3736, Outlet Buah Batu 4026


-- ---------------------------------------------------------------------
-- 3. Viewport peta (bounding box): ST_MakeEnvelope dan operator &&
--    "Hanya outlet yang tampil di layar peta", dikirim frontend saat peta digeser.
--    Urutan ST_MakeEnvelope: xmin (bujur), ymin (lintang), xmax, ymax, SRID.
--    Endpoint: GET /api/outlet?bbox=107.58,-6.95,107.64,-6.88
--    && memeriksa kotak pembatas lewat index, jadi sangat cepat.
-- ---------------------------------------------------------------------
SELECT id, nama
FROM outlet_bandung
WHERE geom && ST_MakeEnvelope(107.58, -6.95, 107.64, -6.88, 4326)
ORDER BY id;
-- hasil: Outlet Dago (1), Outlet Riau (2), Outlet Buah Batu (3),
--        Outlet Pasteur (4), Outlet Kopo (7)


-- ---------------------------------------------------------------------
-- 4. Jarak antara dua objek: ST_Distance pada geography (meter)
--    Endpoint: GET /api/outlet/1/jarak?ke=2
-- ---------------------------------------------------------------------
SELECT a.nama AS dari, b.nama AS ke,
       ROUND(ST_Distance(a.geom::geography, b.geom::geography)) AS jarak_m
FROM outlet_bandung a, outlet_bandung b
WHERE a.nama = 'Outlet Dago' AND b.nama = 'Outlet Riau';
-- hasil: Outlet Dago ke Outlet Riau = 2226 m


-- ---------------------------------------------------------------------
-- 5. Zona penyangga (buffer): ST_Buffer
--    "Gambar lingkaran 500 meter di sekitar Outlet Dago."
--    Pada geography, ST_Buffer menerima meter; hasilnya dikembalikan ke geometry
--    agar bisa diubah ke GeoJSON dan digambar di peta.
--    Endpoint: GET /api/outlet/1/buffer?meter=500
--    Catatan: buffer dipakai untuk MENGGAMBAR zona. Untuk MENYARING objek di
--    dalam jarak tertentu, pakai ST_DWithin (lebih cepat, bisa memakai index).
-- ---------------------------------------------------------------------
SELECT id, nama,
       ST_AsGeoJSON(ST_Buffer(geom::geography, 500)::geometry)::json AS zona
FROM outlet_bandung
WHERE id = 1;
-- hasil: satu baris; kolom zona berisi Polygon GeoJSON (33 titik)


-- ---------------------------------------------------------------------
-- 6. Luas dan keliling: ST_Area dan ST_Perimeter pada geography
--    ST_Area(geography) memberi m2; dibagi 1.000.000 menjadi km2.
--    Endpoint: GET /api/area-layanan/{id}  (tambahkan luas_km2 di properties)
-- ---------------------------------------------------------------------
SELECT nama,
       ROUND((ST_Area(geom::geography) / 1000000)::numeric, 2) AS luas_km2,
       ROUND(ST_Perimeter(geom::geography)::numeric) AS keliling_m
FROM area_layanan
ORDER BY id;
-- hasil: Bandung Utara 26.89 km2 (21005 m), Bandung Tengah 33.61 km2 (23215 m),
--        Bandung Timur 38.50 km2 (25425 m)


-- ---------------------------------------------------------------------
-- 7. Ringkasan per area: spatial join + GROUP BY
--    "Berapa outlet dan total omzet di tiap area layanan?"
--    LEFT JOIN menjaga outlet yang berada di luar semua area (area = NULL).
--    Endpoint: GET /api/area-layanan/ringkasan
-- ---------------------------------------------------------------------
SELECT COALESCE(a.nama, 'Di luar area') AS area,
       count(*)                          AS jumlah_outlet,
       SUM(o.omzet_jt)                   AS total_omzet_jt
FROM outlet_bandung o
LEFT JOIN area_layanan a ON ST_Within(o.geom, a.geom)
GROUP BY a.nama
ORDER BY jumlah_outlet DESC, area;
-- hasil: Bandung Timur 4 outlet (196 jt), Bandung Tengah 3 (257 jt), Bandung Utara 3 (293 jt)


-- ---------------------------------------------------------------------
-- 8. Titik pusat poligon: ST_Centroid
--    Untuk menaruh label nama area di tengah poligon pada peta.
-- ---------------------------------------------------------------------
SELECT nama,
       ROUND(ST_X(ST_Centroid(geom))::numeric, 4) AS lng,
       ROUND(ST_Y(ST_Centroid(geom))::numeric, 4) AS lat
FROM area_layanan
ORDER BY id;
-- hasil: Bandung Utara (107.6125, -6.88), Bandung Tengah (107.6125, -6.925),
--        Bandung Timur (107.675, -6.9125)


-- =====================================================================
-- Menjadikan query di atas sebuah endpoint: polanya sama dengan /api/lokasi/terdekat.
-- Contoh KNN (tidak dijalankan di sini):
--
--   @app.get("/api/outlet/terdekat")
--   def outlet_terdekat(
--       lng: float = Query(ge=-180, le=180),
--       lat: float = Query(ge=-90, le=90),
--       n: int = Query(default=5, ge=1, le=50),
--   ):
--       sql = """WITH titik AS (SELECT ST_SetSRID(ST_MakePoint(%s, %s), 4326) AS g)
--                SELECT o.id, o.nama,
--                       ROUND(ST_Distance(o.geom::geography, titik.g::geography)) AS jarak_m
--                FROM outlet_bandung o, titik
--                ORDER BY o.geom <-> titik.g
--                LIMIT %s"""
--       with get_conn() as conn:
--           rows = conn.execute(sql, (lng, lat, n)).fetchall()
--
-- Ingat: nilai dari pengguna selalu lewat %s, tidak pernah digabung ke string SQL.
-- =====================================================================
