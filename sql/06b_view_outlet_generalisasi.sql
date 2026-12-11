-- =====================================================================
-- MINGGU 6 SESI 2: generalisasi koordinat (koordinat presisi tidak keluar lewat API)
-- Jalankan sebagai postgres di database training_lmma.
-- Aman dijalankan ulang: VIEW dibuat ulang dengan CREATE OR REPLACE.
--
-- Ide: API publik tidak membaca tabel outlet_bandung (koordinat asli),
-- melainkan VIEW yang titiknya di-snap ke grid. Posisi di peta tetap masuk akal,
-- tetapi lokasi persis outlet tidak bisa dibaca dari response.
-- =====================================================================

-- 1. VIEW titik outlet yang sudah digeneralisasi
--    ST_SnapToGrid(geom, 0.001): setiap koordinat dibulatkan ke kelipatan 0.001 derajat
--    (sekitar 110 meter di Bandung). Ubah 0.001 menjadi 0.0001 untuk ~11 meter.
CREATE OR REPLACE VIEW v_outlet_umum AS
SELECT o.id, o.nama, o.kategori, o.omzet_jt,
       a.nama AS area,
       ST_AsGeoJSON(ST_SnapToGrid(o.geom, 0.001))::json AS geometry
FROM outlet_bandung o
LEFT JOIN area_layanan a ON ST_Within(o.geom, a.geom);

-- 2. api_user boleh membaca view ini
GRANT SELECT ON v_outlet_umum TO api_user;

-- 3. Bandingkan koordinat asli dan hasil generalisasi (jalankan sebagai postgres)
SELECT o.nama,
       ST_X(o.geom) AS lng_asli, ST_Y(o.geom) AS lat_asli,
       u.geometry->'coordinates' AS koordinat_umum
FROM outlet_bandung o
JOIN v_outlet_umum u ON u.id = o.id
ORDER BY o.id;
-- contoh: Outlet Dago asli (107.6135, -6.885) -> umum [107.613, -6.885]

-- 4. (Diskusi) Hak akses yang lebih ketat:
--    Kalau API publik TIDAK BOLEH membaca koordinat asli sama sekali, cabut hak tabelnya:
--      REVOKE SELECT ON outlet_bandung FROM api_user;
--    Hati-hati: endpoint lain yang masih membaca outlet_bandung (misalnya /api/outlet.geojson,
--    KNN, dan tile di bawah) akan ikut gagal. Di kelas ini hak itu tetap diberikan,
--    supaya peserta bisa membandingkan versi "asli" dan versi "umum".
