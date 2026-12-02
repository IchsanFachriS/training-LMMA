-- =====================================================================
-- MINGGU 5 SESI 1 (bagian A): beri api_user hak MENAMBAH data (INSERT)
-- Jalankan sebagai postgres di database training_lmma (Query Tool).
-- Prasyarat: sql/00 dan sql/01 Minggu 4 sudah dijalankan.
-- Skrip ini tidak menghasilkan error, jadi aman dijalankan sekaligus (Ctrl+A, lalu F5).
-- =====================================================================

-- 1. Kondisi awal: api_user belum boleh INSERT
SELECT has_table_privilege('api_user', 'lokasi', 'INSERT')                 AS boleh_insert,
       has_sequence_privilege('api_user', 'lokasi_id_seq', 'USAGE')        AS boleh_pakai_sequence;
-- Hasil: false, false

-- 2. Beri hak INSERT pada tabel lokasi
GRANT INSERT ON lokasi TO api_user;

-- 3. Kolom id memakai SEQUENCE (nomor urut otomatis). api_user juga harus boleh memakainya.
--    Jika langkah ini dilewati, POST /api/lokasi menghasilkan 500 dengan pesan di terminal:
--    permission denied for sequence lokasi_id_seq
GRANT USAGE, SELECT ON SEQUENCE lokasi_id_seq TO api_user;

-- 4. Periksa lagi
SELECT has_table_privilege('api_user', 'lokasi', 'INSERT')                 AS boleh_insert,
       has_sequence_privilege('api_user', 'lokasi_id_seq', 'USAGE')        AS boleh_pakai_sequence,
       has_table_privilege('api_user', 'lokasi', 'UPDATE')                 AS boleh_update;
-- Hasil: true, true, false (UPDATE baru diberi di bagian B)

-- 5. Daftar hak api_user pada tabel lokasi
SELECT privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'api_user' AND table_name = 'lokasi'
ORDER BY privilege_type;
-- Hasil: INSERT dan SELECT
