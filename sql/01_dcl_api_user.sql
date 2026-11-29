-- =====================================================================
-- DCL (Data Control Language): user khusus untuk API, hanya boleh membaca
-- Jalankan sebagai postgres di database training_lmma (Query Tool),
-- SETELAH 00_setup_minggu4.sql (tabel dan VIEW harus sudah ada).
--
-- AMAN dijalankan berkali-kali: role tidak dibuat ganda, GRANT boleh diulang.
-- =====================================================================

-- 1. Buat role yang boleh login (dilewati jika api_user sudah ada)
--    GANTI 'ganti_password_ini' dengan password Anda, lalu samakan di file .env
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'api_user') THEN
    CREATE ROLE api_user WITH LOGIN PASSWORD 'ganti_password_ini';
  END IF;
END
$$;

-- Jika api_user sudah ada dan Anda lupa passwordnya, ganti dengan:
-- ALTER ROLE api_user WITH PASSWORD 'password_baru';

-- 2. Izinkan terhubung ke database dan melihat schema public
GRANT CONNECT ON DATABASE training_lmma TO api_user;
GRANT USAGE ON SCHEMA public TO api_user;

-- 3. Beri hak SELECT saja pada tabel dan VIEW yang dibaca API
GRANT SELECT ON lokasi, outlet_bandung, area_layanan, v_outlet_geojson TO api_user;

-- 4. Cek hak yang sudah diberikan (harus muncul 4 baris, semuanya SELECT)
SELECT table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'api_user' AND table_schema = 'public'
ORDER BY table_name;

-- 5. Uji (SET ROLE membuat sesi berjalan sebagai api_user)
--    Jalankan blok ini TERPISAH. Baris DELETE memang akan ERROR dan itu benar.
--    Jika eksekusi berhenti di ERROR, jalankan RESET ROLE; secara manual.
SET ROLE api_user;
SELECT count(*) FROM lokasi;      -- berhasil
DELETE FROM lokasi;               -- ERROR: permission denied for table lokasi
RESET ROLE;

-- 6. Mencabut hak (REVOKE)
-- REVOKE SELECT ON lokasi FROM api_user;
-- Pertemuan berikutnya: GRANT INSERT, UPDATE, DELETE ON lokasi TO api_user;
