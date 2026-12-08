-- =====================================================================
-- MINGGU 6 SESI 1: data untuk peta tematik (choropleth) area layanan
-- Jalankan sebagai postgres di database training_lmma.
-- Aman dijalankan ulang: VIEW dibuat ulang dengan CREATE OR REPLACE.
-- =====================================================================

-- 1. VIEW ringkasan per area: jumlah outlet, total omzet, capaian target
--    capaian_pct = total omzet dibanding target area (keduanya dalam juta rupiah)
CREATE OR REPLACE VIEW v_area_ringkasan AS
SELECT a.id, a.kode, a.nama, a.target,
       count(o.id)                              AS jumlah_outlet,
       COALESCE(SUM(o.omzet_jt), 0)             AS total_omzet_jt,
       ROUND(COALESCE(SUM(o.omzet_jt), 0) * 100.0 / a.target) AS capaian_pct,
       ST_AsGeoJSON(a.geom)::json               AS geometry
FROM area_layanan a
LEFT JOIN outlet_bandung o ON ST_Within(o.geom, a.geom)
GROUP BY a.id;

-- 2. api_user hanya boleh MEMBACA view ini
GRANT SELECT ON v_area_ringkasan TO api_user;

-- 3. Cek hasil
SELECT nama, target, jumlah_outlet, total_omzet_jt, capaian_pct
FROM v_area_ringkasan
ORDER BY id;
-- hasil (data awal 10 outlet):
--   Bandung Utara   target 300, 3 outlet, 293 jt, 98 %
--   Bandung Tengah  target 450, 3 outlet, 257 jt, 57 %
--   Bandung Timur   target 250, 4 outlet, 196 jt, 78 %
