-- =====================================================================
-- MINGGU 7: tabel untuk layer hasil upload (GeoJSON / Shapefile .zip)
-- Jalankan sebagai postgres di database training_lmma.
-- Aman dijalankan ulang: memakai IF NOT EXISTS dan GRANT yang sama.
--
-- Satu upload = satu baris di layer_upload (metadata layer)
--               + banyak baris di fitur_upload (satu baris per fitur).
-- Dengan dua tabel tetap, API tidak perlu membuat tabel baru tiap upload,
-- dan nama layer dari pengguna tidak pernah ikut menjadi nama tabel.
-- =====================================================================

CREATE TABLE IF NOT EXISTS layer_upload (
  id           SERIAL PRIMARY KEY,
  nama         VARCHAR(100) NOT NULL,
  nama_file    VARCHAR(200) NOT NULL,
  tipe_geom    VARCHAR(30)  NOT NULL,
  jumlah_fitur INTEGER      NOT NULL CHECK (jumlah_fitur > 0),
  epsg_asal    INTEGER,
  dibuat       TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS fitur_upload (
  id       SERIAL PRIMARY KEY,
  layer_id INTEGER NOT NULL REFERENCES layer_upload(id) ON DELETE CASCADE,
  properti JSONB   NOT NULL DEFAULT '{}',
  geom     geometry(Geometry, 4326) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_fitur_upload_layer ON fitur_upload (layer_id);
CREATE INDEX IF NOT EXISTS idx_fitur_upload_geom  ON fitur_upload USING GIST (geom);

-- api_user: baca, tambah, dan hapus layer (tidak ada UPDATE: layer diganti dengan upload ulang).
-- DELETE cukup di layer_upload: fitur_upload ikut terhapus lewat ON DELETE CASCADE.
GRANT SELECT, INSERT, DELETE ON layer_upload TO api_user;
GRANT SELECT, INSERT         ON fitur_upload TO api_user;
GRANT USAGE ON SEQUENCE layer_upload_id_seq, fitur_upload_id_seq TO api_user;

-- Cek
SELECT 'layer_upload' t, count(*) FROM layer_upload UNION ALL
SELECT 'fitur_upload', count(*) FROM fitur_upload;
