-- =====================================================================
-- MINGGU 5 SESI 1 (bagian A): beri api_user hak MENAMBAH data (INSERT)
-- Jalankan sebagai postgres di database training_lmma (Query Tool).
-- Prasyarat: sql/00 dan sql/01 Minggu 4 sudah dijalankan.
-- =====================================================================

-- 1. Sebelum diberi hak, coba dulu sebagai api_user: harus GAGAL
SET ROLE api_user;
INSERT INTO lokasi (nama, jenis, geom)
VALUES ('Uji Coba', 'gudang', ST_SetSRID(ST_MakePoint(107.6, -6.9), 4326));
-- ERROR: permission denied for table lokasi
RESET ROLE;

-- 2. Beri hak INSERT pada tabel lokasi
GRANT INSERT ON lokasi TO api_user;

-- 3. Kolom id memakai SEQUENCE (nomor urut otomatis).
--    api_user juga harus boleh memakai sequence itu, kalau tidak:
--    ERROR: permission denied for sequence lokasi_id_seq
GRANT USAGE, SELECT ON SEQUENCE lokasi_id_seq TO api_user;

-- 4. Uji lagi sebagai api_user. ROLLBACK membatalkan, jadi data uji tidak tersimpan.
BEGIN;
SET ROLE api_user;
INSERT INTO lokasi (nama, jenis, geom)
VALUES ('Uji Coba', 'gudang', ST_SetSRID(ST_MakePoint(107.6, -6.9), 4326));   -- berhasil
UPDATE lokasi SET nama = 'x' WHERE id = 1;                                   -- ERROR: permission denied (UPDATE belum diberi)
ROLLBACK;

-- 5. Periksa hak api_user pada tabel lokasi
SELECT privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'api_user' AND table_name = 'lokasi'
ORDER BY privilege_type;
-- Hasil yang benar: INSERT dan SELECT saja
