-- =====================================================
-- 04_cek_dan_analisis.sql
-- A. Cek kualitas data
-- B. View keterjangkauan (siap dipakai GeoServer/WebGIS)
-- C. Ringkasan jawaban: seberapa terjangkau sekolah & faskes
--    dari halte Suroboyo Bus?
-- Jarak jalan kaki dipakai 500 m (ubah sesuai kebutuhan).
-- =====================================================

SET search_path = geoportal, public;

-- -----------------------------------------------------
-- A. Cek kualitas data
-- -----------------------------------------------------
SELECT 'rute_bus' AS tabel, COUNT(*) AS total,
       COUNT(*) FILTER (WHERE NOT ST_IsValid(geom)) AS geom_tidak_valid,
       string_agg(DISTINCT ST_SRID(geom)::text, ',') AS srid
FROM rute_bus
UNION ALL
SELECT 'halte', COUNT(*), COUNT(*) FILTER (WHERE NOT ST_IsValid(geom)),
       string_agg(DISTINCT ST_SRID(geom)::text, ',') FROM halte
UNION ALL
SELECT 'sekolah', COUNT(*), COUNT(*) FILTER (WHERE NOT ST_IsValid(geom)),
       string_agg(DISTINCT ST_SRID(geom)::text, ',') FROM sekolah
UNION ALL
SELECT 'faskes', COUNT(*), COUNT(*) FILTER (WHERE NOT ST_IsValid(geom)),
       string_agg(DISTINCT ST_SRID(geom)::text, ',') FROM faskes;

-- -----------------------------------------------------
-- B. View keterjangkauan
--    Setiap sekolah/faskes diberi jarak ke halte Suroboyo Bus
--    terdekat (meter) dan status terjangkau (<= 500 m).
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_sekolah_akses AS
SELECT s.id, s.nama, s.jenjang,
       h.nama      AS halte_terdekat,
       h.nama_rute AS rute_halte,
       round(ST_Distance(s.geom::geography, h.geom::geography)::numeric, 1) AS jarak_m,
       ST_Distance(s.geom::geography, h.geom::geography) <= 500 AS terjangkau,
       s.geom
FROM sekolah s
CROSS JOIN LATERAL (
    SELECT nama, nama_rute, geom
    FROM halte
    WHERE moda = 'Suroboyo Bus'
    ORDER BY halte.geom <-> s.geom
    LIMIT 1
) h;

CREATE OR REPLACE VIEW v_faskes_akses AS
SELECT f.id, f.nama, f.jenis,
       h.nama      AS halte_terdekat,
       h.nama_rute AS rute_halte,
       round(ST_Distance(f.geom::geography, h.geom::geography)::numeric, 1) AS jarak_m,
       ST_Distance(f.geom::geography, h.geom::geography) <= 500 AS terjangkau,
       f.geom
FROM faskes f
CROSS JOIN LATERAL (
    SELECT nama, nama_rute, geom
    FROM halte
    WHERE moda = 'Suroboyo Bus'
    ORDER BY halte.geom <-> f.geom
    LIMIT 1
) h;

-- -----------------------------------------------------
-- C. Ringkasan jawaban
-- -----------------------------------------------------
-- C1. Sekolah per jenjang
SELECT jenjang,
       COUNT(*) AS jumlah,
       COUNT(*) FILTER (WHERE terjangkau) AS terjangkau_500m,
       round(100.0 * COUNT(*) FILTER (WHERE terjangkau) / COUNT(*), 1) AS persen,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY jarak_m)::numeric, 0) AS median_jarak_m
FROM v_sekolah_akses
GROUP BY jenjang
ORDER BY jumlah DESC;

-- C2. Faskes per jenis
SELECT jenis,
       COUNT(*) AS jumlah,
       COUNT(*) FILTER (WHERE terjangkau) AS terjangkau_500m,
       round(100.0 * COUNT(*) FILTER (WHERE terjangkau) / COUNT(*), 1) AS persen,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY jarak_m)::numeric, 0) AS median_jarak_m
FROM v_faskes_akses
GROUP BY jenis;

-- C3. Halte Suroboyo Bus yang paling banyak melayani fasilitas
--     (jumlah sekolah + faskes dalam radius 500 m)
SELECT * FROM (
    SELECT h.nama, h.nama_rute,
           (SELECT COUNT(*) FROM sekolah s
             WHERE ST_DWithin(s.geom::geography, h.geom::geography, 500)) AS sekolah_500m,
           (SELECT COUNT(*) FROM faskes f
             WHERE ST_DWithin(f.geom::geography, h.geom::geography, 500)) AS faskes_500m
    FROM (SELECT DISTINCT ON (geom) nama, nama_rute, geom
          FROM halte WHERE moda = 'Suroboyo Bus') h
) x
ORDER BY sekolah_500m + faskes_500m DESC
LIMIT 10;
