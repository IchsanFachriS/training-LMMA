-- =====================================================================
-- SETUP MINGGU 4: menyiapkan data untuk API
-- Jalankan sebagai postgres di database training_lmma (Query Tool).
--
-- AMAN dijalankan berkali-kali dan di database yang sudah berisi tabel
-- Minggu 2-3:
--   - tabel yang sudah ada TIDAK dihapus dan tidak diubah
--   - data contoh hanya dimasukkan jika tabelnya masih kosong
--   - VIEW v_outlet_geojson selalu dibuat ulang (VIEW tidak menyimpan data)
-- =====================================================================
CREATE EXTENSION IF NOT EXISTS postgis;

-- 1. Tabel (dibuat hanya jika belum ada)
CREATE TABLE IF NOT EXISTS lokasi (
  id         SERIAL PRIMARY KEY,
  nama       VARCHAR(100) NOT NULL,
  jenis      VARCHAR(50)  NOT NULL,
  kapasitas  INTEGER DEFAULT 0 CHECK (kapasitas >= 0),
  dibuat     TIMESTAMP DEFAULT NOW(),
  geom       geometry(Point, 4326)
);

CREATE TABLE IF NOT EXISTS outlet_bandung (
  id       SERIAL PRIMARY KEY,
  nama     VARCHAR(100) NOT NULL,
  kategori VARCHAR(50),
  omzet_jt INTEGER,
  karyawan INTEGER,
  geom     geometry(Point, 4326)
);

CREATE TABLE IF NOT EXISTS area_layanan (
  id     SERIAL PRIMARY KEY,
  kode   VARCHAR(20),
  nama   VARCHAR(100),
  target INTEGER,
  geom   geometry(Polygon, 4326)
);

-- 2. Data contoh (hanya jika tabel masih kosong)
INSERT INTO lokasi (nama, jenis, kapasitas, geom)
SELECT * FROM (VALUES
  ('Kantor Bandung', 'kantor', 75,  ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326)),
  ('Gudang Utara',   'gudang', 200, ST_SetSRID(ST_MakePoint(107.6105, -6.8790), 4326)),
  ('Outlet Selatan', 'outlet', 20,  ST_SetSRID(ST_MakePoint(107.6150, -6.9400), 4326)),
  ('Gudang Timur',   'gudang', 150, ST_SetSRID(ST_MakePoint(107.6186, -6.9022), 4326))
) AS v(nama, jenis, kapasitas, geom)
WHERE NOT EXISTS (SELECT 1 FROM lokasi);

INSERT INTO outlet_bandung (nama, kategori, omzet_jt, karyawan, geom)
SELECT * FROM (VALUES
  ('Outlet Dago',        'retail', 85,  6, ST_SetSRID(ST_MakePoint(107.6135, -6.8850), 4326)),
  ('Outlet Riau',        'kafe',   120, 9, ST_SetSRID(ST_MakePoint(107.6185, -6.9045), 4326)),
  ('Outlet Buah Batu',   'retail', 64,  5, ST_SetSRID(ST_MakePoint(107.6300, -6.9450), 4326)),
  ('Outlet Pasteur',     'kafe',   98,  7, ST_SetSRID(ST_MakePoint(107.5930, -6.8930), 4326)),
  ('Outlet Antapani',    'retail', 52,  4, ST_SetSRID(ST_MakePoint(107.6600, -6.9150), 4326)),
  ('Outlet Cicaheum',    'retail', 47,  4, ST_SetSRID(ST_MakePoint(107.6520, -6.9020), 4326)),
  ('Outlet Kopo',        'kafe',   73,  6, ST_SetSRID(ST_MakePoint(107.5880, -6.9450), 4326)),
  ('Outlet Setiabudi',   'kafe',   110, 8, ST_SetSRID(ST_MakePoint(107.5970, -6.8700), 4326)),
  ('Outlet Ujungberung', 'retail', 39,  3, ST_SetSRID(ST_MakePoint(107.6980, -6.9100), 4326)),
  ('Outlet Kiaracondong','retail', 58,  5, ST_SetSRID(ST_MakePoint(107.6420, -6.9250), 4326))
) AS v(nama, kategori, omzet_jt, karyawan, geom)
WHERE NOT EXISTS (SELECT 1 FROM outlet_bandung);

INSERT INTO area_layanan (kode, nama, target, geom)
SELECT * FROM (VALUES
  ('A-UTR', 'Bandung Utara',  300, ST_SetSRID(ST_MakeEnvelope(107.585, -6.90, 107.64, -6.86), 4326)),
  ('A-TGH', 'Bandung Tengah', 450, ST_SetSRID(ST_MakeEnvelope(107.585, -6.95, 107.64, -6.90), 4326)),
  ('A-TMR', 'Bandung Timur',  250, ST_SetSRID(ST_MakeEnvelope(107.64, -6.935, 107.71, -6.89), 4326))
) AS v(kode, nama, target, geom)
WHERE NOT EXISTS (SELECT 1 FROM area_layanan);

-- 3. Index spasial (dibuat hanya jika belum ada)
CREATE INDEX IF NOT EXISTS idx_outlet_geom ON outlet_bandung USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_area_geom   ON area_layanan   USING GIST (geom);

-- 4. VIEW untuk endpoint /api/outlet.geojson (outlet + nama area layanan)
--    Dibuat ulang agar pasti sama dengan yang dipakai kode API.
--    Setelah file ini, jalankan 01_dcl_api_user.sql untuk memberi hak SELECT.
DROP VIEW IF EXISTS v_outlet_geojson;
CREATE VIEW v_outlet_geojson AS
SELECT o.id, o.nama, o.kategori, o.omzet_jt,
       a.nama AS area,
       ST_AsGeoJSON(o.geom)::json AS geometry
FROM outlet_bandung o
LEFT JOIN area_layanan a ON ST_Within(o.geom, a.geom);

-- 5. Cek hasil: jumlah baris tiap objek (tidak boleh error)
SELECT 'lokasi' AS objek, count(*) AS baris FROM lokasi UNION ALL
SELECT 'outlet_bandung', count(*) FROM outlet_bandung UNION ALL
SELECT 'area_layanan', count(*) FROM area_layanan UNION ALL
SELECT 'v_outlet_geojson', count(*) FROM v_outlet_geojson;
