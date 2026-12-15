-- =====================================================
-- queries.sql — Query spasial inti Mini Geoportal
-- Fasilitas Publik Surabaya (syarat 02: >= 3 query spasial,
-- termasuk intersection dan proximity).
-- Jalankan blok demi blok di pgAdmin (blok -> F5).
-- =====================================================

SET search_path = geoportal, public;

-- -----------------------------------------------------
-- Q1. INTERSECTION (titik dalam poligon)
--     Jumlah sekolah, faskes, dan halte Suroboyo Bus per kecamatan.
--     LEFT JOIN agar kecamatan tanpa fasilitas tetap muncul (0).
-- -----------------------------------------------------
SELECT k.nama AS kecamatan,
       COUNT(DISTINCT s.id) AS jml_sekolah,
       COUNT(DISTINCT f.id) AS jml_faskes,
       COUNT(DISTINCT h.geom) FILTER (WHERE h.moda = 'Suroboyo Bus') AS jml_halte_sb
FROM batas_kecamatan k
LEFT JOIN sekolah s ON ST_Intersects(k.geom, s.geom)
LEFT JOIN faskes  f ON ST_Intersects(k.geom, f.geom)
LEFT JOIN halte   h ON ST_Intersects(k.geom, h.geom)
GROUP BY k.id, k.nama
ORDER BY jml_sekolah DESC;

-- -----------------------------------------------------
-- Q2. PROXIMITY (radius)
--     Sekolah per jenjang yang berjarak <= 500 m dari halte
--     Suroboyo Bus. ST_DWithin memakai index GiST geography.
-- -----------------------------------------------------
SELECT s.jenjang,
       COUNT(*) AS jumlah,
       COUNT(*) FILTER (WHERE EXISTS (
           SELECT 1 FROM halte h
           WHERE h.moda = 'Suroboyo Bus'
             AND ST_DWithin(s.geom::geography, h.geom::geography, 500)
       )) AS terjangkau_500m
FROM sekolah s
GROUP BY s.jenjang
ORDER BY jumlah DESC;

-- -----------------------------------------------------
-- Q3. NEAREST NEIGHBOUR (KNN, operator <->)
--     Halte Suroboyo Bus terdekat dari setiap puskesmas,
--     diurutkan dari yang paling jauh.
-- -----------------------------------------------------
SELECT f.nama AS puskesmas,
       h.nama AS halte_terdekat,
       h.nama_rute,
       round(ST_Distance(f.geom::geography, h.geom::geography)) AS jarak_m
FROM faskes f
CROSS JOIN LATERAL (
    SELECT nama, nama_rute, geom FROM halte
    WHERE moda = 'Suroboyo Bus'
    ORDER BY halte.geom <-> f.geom
    LIMIT 1
) h
WHERE f.jenis = 'Puskesmas'
ORDER BY jarak_m DESC;

-- -----------------------------------------------------
-- Q4. OVERLAY (ST_Buffer -> ST_Union -> ST_Intersection -> ST_Area)
--     Persentase luas tiap kecamatan yang tercakup radius
--     500 m halte Suroboyo Bus. Luas dihitung di EPSG:32749
--     (UTM 49S, meter) lalu dibagi 10.000 -> hektar.
-- -----------------------------------------------------
WITH cakupan AS (
    SELECT ST_Union(ST_Buffer(ST_Transform(geom, 32749), 500)) AS g
    FROM (SELECT DISTINCT geom FROM halte WHERE moda = 'Suroboyo Bus') h
)
SELECT k.nama AS kecamatan,
       round((ST_Area(ST_Transform(k.geom, 32749)) / 10000)::numeric, 1) AS luas_ha,
       round((ST_Area(ST_Intersection(ST_Transform(k.geom, 32749), c.g)) / 10000)::numeric, 1)
           AS luas_tercakup_ha,
       round((100 * ST_Area(ST_Intersection(ST_Transform(k.geom, 32749), c.g))
              / ST_Area(ST_Transform(k.geom, 32749)))::numeric, 1) AS persen_tercakup
FROM batas_kecamatan k, cakupan c
ORDER BY persen_tercakup;

-- -----------------------------------------------------
-- Q5. Fungsi berparameter yang dipakai aplikasi
-- -----------------------------------------------------
-- Keterjangkauan semua fasilitas, radius 500 m, moda Suroboyo Bus
SELECT kategori, COUNT(*) AS jumlah, COUNT(*) FILTER (WHERE terjangkau) AS terjangkau
FROM fn_akses_fasilitas(500, 'Suroboyo Bus')
GROUP BY kategori;

-- Fasilitas dalam radius 1 km dari Tugu Pahlawan
SELECT * FROM fn_fasilitas_dalam_radius(112.7378, -7.2458, 1000);

-- Ringkasan per kecamatan
SELECT kecamatan, jml_halte, persen_sekolah, persen_faskes
FROM fn_ringkasan_kecamatan(500, 'Suroboyo Bus')
ORDER BY persen_sekolah;

-- -----------------------------------------------------
-- Q6. Bukti index GiST dipakai
-- -----------------------------------------------------
ANALYZE;
SET enable_seqscan = off;   -- paksa planner menunjukkan index (tabel kecil)
EXPLAIN ANALYZE
SELECT COUNT(*) FROM sekolah s
WHERE ST_DWithin(s.geom::geography,
                 ST_SetSRID(ST_MakePoint(112.7378, -7.2458), 4326)::geography, 1000);
RESET enable_seqscan;
