-- =====================================================================
-- MINGGU 5 SESI 1 (bagian B): beri api_user hak MENGUBAH dan MENGHAPUS data
-- Jalankan sebagai postgres di database training_lmma (Query Tool).
-- Prasyarat: sql/02_dcl_insert.sql sudah dijalankan.
-- Skrip ini tidak menghasilkan error, jadi aman dijalankan sekaligus (Ctrl+A, lalu F5).
-- =====================================================================

-- 1. Hak UPDATE dan DELETE pada tabel lokasi
GRANT UPDATE, DELETE ON lokasi TO api_user;

-- 2. Tabel kecil untuk latihan error 409 (foreign key).
--    Lokasi id 1 sudah punya data kunjungan, jadi DELETE /api/lokasi/1 akan ditolak (409).
CREATE TABLE IF NOT EXISTS kunjungan_demo (
  id        SERIAL PRIMARY KEY,
  lokasi_id INTEGER NOT NULL REFERENCES lokasi(id),
  tanggal   DATE DEFAULT CURRENT_DATE
);
INSERT INTO kunjungan_demo (lokasi_id)
SELECT 1 WHERE NOT EXISTS (SELECT 1 FROM kunjungan_demo WHERE lokasi_id = 1);

-- 3. Transaksi: BEGIN ... ROLLBACK membatalkan semua perubahan, aman untuk berlatih.
BEGIN;
UPDATE lokasi SET kapasitas = 999 WHERE id = 2;
SELECT id, nama, kapasitas FROM lokasi WHERE id = 2;     -- 999 (sementara)
ROLLBACK;
SELECT id, nama, kapasitas FROM lokasi WHERE id = 2;     -- kembali ke nilai awal

-- 4. BAHAYA: UPDATE tanpa WHERE mengenai SEMUA baris.
--    Lihat jumlah barisnya di hasil ("n rows affected"), lalu ROLLBACK.
BEGIN;
UPDATE lokasi SET kapasitas = 0;
ROLLBACK;

-- 5. Periksa hak api_user pada tabel lokasi
SELECT privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'api_user' AND table_name = 'lokasi'
ORDER BY privilege_type;
-- Hasil: DELETE, INSERT, SELECT, UPDATE

-- 6. Hak yang TIDAK diberikan: api_user tetap tidak boleh menghapus tabel atau mengosongkannya
SELECT has_table_privilege('api_user', 'lokasi', 'TRUNCATE') AS boleh_truncate;
-- Hasil: false

-- 7. Prinsip least privilege: kalau suatu tahap tidak butuh hapus, cabut saja
-- REVOKE DELETE ON lokasi FROM api_user;
