-- =====================================================================
-- DCL (Data Control Language): user khusus untuk API, hanya boleh membaca
-- Jalankan sebagai postgres di database training_lmma (Query Tool).
-- =====================================================================

-- 1. Buat role yang boleh login
CREATE ROLE api_user WITH LOGIN PASSWORD 'ganti_password_ini';

-- 2. Izinkan terhubung ke database dan melihat schema public
GRANT CONNECT ON DATABASE training_lmma TO api_user;
GRANT USAGE ON SCHEMA public TO api_user;

-- 3. Beri hak SELECT saja pada tabel dan VIEW yang dibaca API
GRANT SELECT ON lokasi, outlet_bandung, area_layanan, v_outlet_geojson TO api_user;

-- 4. Uji (SET ROLE membuat sesi berjalan sebagai api_user)
SET ROLE api_user;
SELECT count(*) FROM lokasi;      -- berhasil
INSERT INTO area_layanan (kode, nama, target) VALUES ('X', 'uji', 1);  -- ERROR: permission denied (api_user hanya SELECT)
RESET ROLE;

-- 5. Mencabut hak (REVOKE)
-- REVOKE SELECT ON lokasi FROM api_user;
-- Minggu 5: GRANT INSERT, UPDATE, DELETE ON lokasi TO api_user;
