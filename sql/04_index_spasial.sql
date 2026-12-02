-- =====================================================================
-- MINGGU 5 SESI 2: index spasial (GiST) untuk query radius
-- Jalankan sebagai postgres (pemilik tabel) di database training_lmma.
-- api_user tidak perlu hak baru: query radius hanya membaca (SELECT).
-- =====================================================================

-- 1. Index GiST agar ST_DWithin tidak membaca semua baris.
--    Query radius memakai geom::geography, jadi indexnya harus pada ekspresi yang SAMA.
--    Index biasa pada kolom geom tidak dipakai oleh query yang memakai ::geography.
CREATE INDEX IF NOT EXISTS idx_lokasi_geog ON lokasi USING GIST ((geom::geography));

-- 2. Pastikan hak api_user tidak bertambah (tetap INSERT, SELECT, UPDATE, DELETE dari Sesi 1)
SELECT privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'api_user' AND table_name = 'lokasi'
ORDER BY privilege_type;

-- 3. Uji query radius langsung di SQL: lokasi dalam 2000 meter dari Kantor Bandung
SELECT nama, jenis,
       ROUND(ST_Distance(geom::geography,
             ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326)::geography)) AS jarak_m
FROM lokasi
WHERE ST_DWithin(geom::geography,
                 ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326)::geography,
                 2000)
ORDER BY jarak_m;

-- 4. Bukti index terpakai. Tabel masih kecil, jadi kita paksa planner memakai index.
--    Hasil yang benar: "Index Scan using idx_lokasi_geog". (Pada tabel kecil, tanpa pemaksaan
--    PostgreSQL memilih Seq Scan karena lebih murah; itu normal.)
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN SELECT 1 FROM lokasi
WHERE ST_DWithin(geom::geography,
                 ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326)::geography, 2000);
ROLLBACK;

-- 5. Ukuran radius SELALU meter karena memakai tipe geography.
--    Tanpa ::geography, ST_DWithin pada SRID 4326 memakai satuan derajat (salah untuk "meter").
