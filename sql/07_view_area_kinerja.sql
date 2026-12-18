-- UPDATE DATA TABEL "lokasi"
INSERT INTO lokasi (nama, jenis, kapasitas, geom)
VALUES
('Gudang Cimahi', 'gudang', 180, ST_SetSRID(ST_MakePoint(107.5420, -6.8722), 4326)),
('Kantor Cabang Buah Batu', 'kantor', 40, ST_SetSRID(ST_MakePoint(107.6310, -6.9460), 4326)),
('Outlet Dago Atas', 'outlet', 25, ST_SetSRID(ST_MakePoint(107.6190, -6.8590), 4326)),
('Gudang Gedebage', 'gudang', 320, ST_SetSRID(ST_MakePoint(107.6930, -6.9380), 4326)),
('Outlet Pasir Kaliki', 'outlet', 18, ST_SetSRID(ST_MakePoint(107.5960, -6.9070), 4326));

-- 1. 
-- A. VIEW KINERJA AREA

CREATE OR REPLACE VIEW v_area_kinerja AS
SELECT a.id, a.nama AS area,
ROUND((ST_Area(a.geom::geography) / 1000000)::numeric, 2) AS luas_km2,
COUNT (o.*) AS jumlah_outlet,
ROUND(AVG(o.omzet_jt)::numeric, 1) AS rata_omzet_jt,
ST_AsGeoJSON(a.geom)::json AS geometry,
ST_AsGeoJSON(ST_Centroid(a.geom))::json AS label_point
FROM area_layanan a
LEFT JOIN outlet_bandung o ON ST_Within(o.geom, a.geom)
GROUP BY a.id, a.nama, a.geom;

-- B. api_user boleh membaca view ini
GRANT SELECT ON v_area_kinerja TO api_user;

-- 2. Bandingkan hasil untuk endpoint baru (endpoint kedua)
WITH titik AS (
SELECT ST_SetSRID(ST_MakePoint(107.6098, -6.9147), 4326) AS g)
SELECT l.nama,
ROUND(ST_Distance(l.geom::geography, t.g::geography)) AS jarak_m,
row_number() OVER (ORDER BY l.geom <-> t.g) AS urutan
FROM lokasi l, titik t
ORDER BY l.geom <-> t.g;