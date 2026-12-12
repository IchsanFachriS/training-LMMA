-- =====================================================================
-- SETUP MINGGU 4: menyiapkan data untuk API (jalankan di database training_lmma)
-- Membuat ulang tabel lokasi, outlet_bandung, area_layanan, dan VIEW v_outlet_geojson.
-- PERINGATAN: tabel dengan nama sama akan DIHAPUS lalu dibuat ulang.
-- Jika tabel Minggu 2-3 sudah ada di database Anda, file ini tidak perlu dijalankan.
-- =====================================================================
CREATE EXTENSION IF NOT EXISTS postgis;

DROP VIEW  IF EXISTS v_outlet_geojson;
DROP VIEW IF EXISTS v_area_ringkasan;
DROP TABLE IF EXISTS lokasi, outlet_bandung, area_layanan CASCADE;

CREATE TABLE lokasi (
  id         SERIAL PRIMARY KEY,
  nama       VARCHAR(100) NOT NULL,
  jenis      VARCHAR(50)  NOT NULL,
  kapasitas  INTEGER DEFAULT 0 CHECK (kapasitas >= 0),
  dibuat     TIMESTAMP DEFAULT NOW(),
  geom       geometry(Point, 4326)
);
INSERT INTO lokasi (nama, jenis, kapasitas, geom) VALUES
('Kantor Bandung', 'kantor', 75,  ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326)),
('Gudang Utara',   'gudang', 200, ST_SetSRID(ST_MakePoint(107.6105, -6.8790), 4326)),
('Outlet Selatan', 'outlet', 20,  ST_SetSRID(ST_MakePoint(107.6150, -6.9400), 4326)),
('Gudang Timur',   'gudang', 150, ST_SetSRID(ST_MakePoint(107.6186, -6.9022), 4326));

CREATE TABLE outlet_bandung (
  id       SERIAL PRIMARY KEY,
  nama     VARCHAR(100) NOT NULL,
  kategori VARCHAR(50),
  omzet_jt INTEGER,
  karyawan INTEGER,
  geom     geometry(Point, 4326)
);
CREATE TABLE area_layanan (
  id     SERIAL PRIMARY KEY,
  kode   VARCHAR(20),
  nama   VARCHAR(100),
  target INTEGER,
  geom   geometry(Polygon, 4326)
);

INSERT INTO outlet_bandung (nama, kategori, omzet_jt, karyawan, geom) VALUES
('Outlet Dago','retail',85,6,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.6135,-6.885]}'), 4326)),
('Outlet Riau','kafe',120,9,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.6185,-6.9045]}'), 4326)),
('Outlet Buah Batu','retail',64,5,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.63,-6.945]}'), 4326)),
('Outlet Pasteur','kafe',98,7,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.593,-6.893]}'), 4326)),
('Outlet Antapani','retail',52,4,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.66,-6.915]}'), 4326)),
('Outlet Cicaheum','retail',47,4,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.652,-6.902]}'), 4326)),
('Outlet Kopo','kafe',73,6,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.588,-6.945]}'), 4326)),
('Outlet Setiabudi','kafe',110,8,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.597,-6.87]}'), 4326)),
('Outlet Ujungberung','retail',39,3,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.698,-6.91]}'), 4326)),
('Outlet Kiaracondong','retail',58,5,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Point","coordinates":[107.642,-6.925]}'), 4326));

INSERT INTO area_layanan (kode, nama, target, geom) VALUES
('A-UTR','Bandung Utara',300,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Polygon","coordinates":[[[107.585,-6.86],[107.64,-6.86],[107.64,-6.9],[107.585,-6.9],[107.585,-6.86]]]}'), 4326)),
('A-TGH','Bandung Tengah',450,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Polygon","coordinates":[[[107.585,-6.9],[107.64,-6.9],[107.64,-6.95],[107.585,-6.95],[107.585,-6.9]]]}'), 4326)),
('A-TMR','Bandung Timur',250,ST_SetSRID(ST_GeomFromGeoJSON('{"type":"Polygon","coordinates":[[[107.64,-6.89],[107.71,-6.89],[107.71,-6.935],[107.64,-6.935],[107.64,-6.89]]]}'), 4326));

CREATE INDEX idx_outlet_geom ON outlet_bandung USING GIST (geom);
CREATE INDEX idx_area_geom   ON area_layanan   USING GIST (geom);

-- VIEW untuk endpoint /api/outlet.geojson (outlet + nama area layanan)
CREATE VIEW v_outlet_geojson AS
SELECT o.id, o.nama, o.kategori, o.omzet_jt,
       a.nama AS area,
       ST_AsGeoJSON(o.geom)::json AS geometry
FROM outlet_bandung o
LEFT JOIN area_layanan a ON ST_Within(o.geom, a.geom);

SELECT 'lokasi' t, count(*) FROM lokasi UNION ALL
SELECT 'outlet_bandung', count(*) FROM outlet_bandung UNION ALL
SELECT 'area_layanan', count(*) FROM area_layanan UNION ALL
SELECT 'v_outlet_geojson', count(*) FROM v_outlet_geojson;
