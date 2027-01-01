-- =====================================================================
-- MINGGU 9 SESI 1: data besar untuk belajar tile (50.000 titik di Bandung)
-- Jalankan sebagai postgres di database training_lmma.
-- Aman dijalankan ulang: tabel dibuat dari awal lagi.
-- Titiknya BUATAN (acak), hanya untuk latihan.
-- =====================================================================

DROP TABLE IF EXISTS titik_ramai;

CREATE TABLE titik_ramai (
  id       SERIAL PRIMARY KEY,
  nama     VARCHAR(50) NOT NULL,
  kategori VARCHAR(20) NOT NULL,
  nilai    INTEGER     NOT NULL,
  geom     geometry(Point, 4326) NOT NULL
);

-- setseed: angka acaknya selalu sama, jadi hasil di laptop dan server sama
SELECT setseed(0.5);

-- generate_series(1, 50000) membuat 50.000 baris.
-- random() + random() + random() - 1.5 membuat titik lebih padat di tengah kota.
INSERT INTO titik_ramai (nama, kategori, nilai, geom)
SELECT 'Titik ' || i,
       (ARRAY['retail', 'kafe', 'gudang'])[1 + floor(random() * 3)::int],
       (random() * 100)::int,
       ST_SetSRID(ST_MakePoint(
         107.63 + (random() + random() + random() - 1.5) * 0.10,
         -6.915 + (random() + random() + random() - 1.5) * 0.06
       ), 4326)
FROM generate_series(1, 50000) AS i;

-- Index spasial: tanpa ini, setiap tile memeriksa 50.000 baris satu per satu
CREATE INDEX idx_titik_ramai_geom ON titik_ramai USING GIST (geom);
ANALYZE titik_ramai;

-- api_user hanya boleh membaca
GRANT SELECT ON titik_ramai TO api_user;

-- Cek: harus 50000
SELECT count(*) FROM titik_ramai;
