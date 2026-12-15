-- =====================================================
-- 07_fungsi_aplikasi.sql
-- View dan fungsi SQL berparameter yang dipanggil aplikasi
-- Streamlit (syarat 04: hasil filter berasal dari query PostGIS).
-- Jalankan SETELAH 01-06. Aman dijalankan ulang.
-- =====================================================

SET search_path = geoportal, public;

-- -----------------------------------------------------
-- V1. Halte unik: satu baris per lokasi halte
--     (tabel halte menyimpan satu baris per halte-rute)
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_halte_unik AS
SELECT MIN(id)                                          AS id,
       MIN(nama)                                        AS nama,
       string_agg(DISTINCT moda, ', ' ORDER BY moda)    AS moda,
       string_agg(DISTINCT nama_rute, ', ' ORDER BY nama_rute) AS rute,
       COUNT(DISTINCT nama_rute)                        AS jml_rute,
       bool_or(moda = 'Suroboyo Bus')                   AS dilayani_sb,
       bool_or(moda = 'Wira Wiri')                      AS dilayani_ww,
       geom
FROM halte
GROUP BY geom;

-- -----------------------------------------------------
-- V2. Fasilitas gabungan (sekolah + faskes) beserta
--     kecamatan & kelurahan tempatnya (ST_Intersects)
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_fasilitas AS
SELECT 'S-' || s.id      AS uid,
       'Sekolah'::text   AS kategori,
       s.nama, s.jenjang AS jenis,
       kl.kecamatan, kl.nama AS kelurahan,
       s.geom
FROM sekolah s
LEFT JOIN batas_kelurahan kl ON ST_Intersects(kl.geom, s.geom)
UNION ALL
SELECT 'F-' || f.id, 'Faskes', f.nama, f.jenis,
       kl.kecamatan, kl.nama, f.geom
FROM faskes f
LEFT JOIN batas_kelurahan kl ON ST_Intersects(kl.geom, f.geom);

-- -----------------------------------------------------
-- F1. Keterjangkauan fasilitas dari halte terdekat
--     p_r    : radius jalan kaki (meter)
--     p_moda : 'Suroboyo Bus', 'Wira Wiri', atau 'Semua'
-- -----------------------------------------------------
CREATE OR REPLACE FUNCTION fn_akses_fasilitas(
    p_r    double precision,
    p_moda text DEFAULT 'Suroboyo Bus')
RETURNS TABLE (
    uid text, kategori text, nama varchar, jenis varchar,
    kecamatan varchar, kelurahan varchar,
    halte_terdekat varchar, rute_halte text,
    jarak_m numeric, terjangkau boolean,
    geom geometry(Point, 4326))
LANGUAGE sql STABLE AS $$
    SELECT f.uid, f.kategori, f.nama, f.jenis, f.kecamatan, f.kelurahan,
           h.nama, h.rute,
           round(ST_Distance(f.geom::geography, h.geom::geography)::numeric, 1),
           ST_DWithin(f.geom::geography, h.geom::geography, LEAST(p_r, 5000)),
           f.geom
    FROM v_fasilitas f
    CROSS JOIN LATERAL (
        SELECT v.nama, v.rute, v.geom
        FROM v_halte_unik v
        WHERE p_moda = 'Semua'
           OR (p_moda = 'Suroboyo Bus' AND v.dilayani_sb)
           OR (p_moda = 'Wira Wiri'    AND v.dilayani_ww)
        ORDER BY v.geom <-> f.geom
        LIMIT 1
    ) h;
$$;

-- -----------------------------------------------------
-- F2. Fasilitas dalam radius dari titik yang diklik
--     (dibatasi maksimal 5 km)
-- -----------------------------------------------------
CREATE OR REPLACE FUNCTION fn_fasilitas_dalam_radius(
    p_lon double precision,
    p_lat double precision,
    p_r   double precision)
RETURNS TABLE (
    kategori text, nama varchar, jenis text,
    jarak_m numeric, geom geometry(Point, 4326))
LANGUAGE sql STABLE AS $$
    WITH t AS (
        SELECT ST_SetSRID(ST_MakePoint(p_lon, p_lat), 4326)::geography AS g,
               LEAST(p_r, 5000) AS r
    )
    SELECT 'Sekolah', s.nama, s.jenjang::text,
           round(ST_Distance(s.geom::geography, t.g)::numeric, 1), s.geom
    FROM sekolah s, t WHERE ST_DWithin(s.geom::geography, t.g, t.r)
    UNION ALL
    SELECT 'Faskes', f.nama, f.jenis::text,
           round(ST_Distance(f.geom::geography, t.g)::numeric, 1), f.geom
    FROM faskes f, t WHERE ST_DWithin(f.geom::geography, t.g, t.r)
    UNION ALL
    SELECT 'Halte', v.nama, v.moda,
           round(ST_Distance(v.geom::geography, t.g)::numeric, 1), v.geom
    FROM v_halte_unik v, t WHERE ST_DWithin(v.geom::geography, t.g, t.r)
    ORDER BY 4;
$$;

-- -----------------------------------------------------
-- F3. Ringkasan keterjangkauan per kecamatan
--     (geometri disederhanakan agar ringan di browser)
-- -----------------------------------------------------
CREATE OR REPLACE FUNCTION fn_ringkasan_kecamatan(
    p_r    double precision,
    p_moda text DEFAULT 'Suroboyo Bus')
RETURNS TABLE (
    kecamatan varchar, jml_halte bigint,
    jml_sekolah bigint, sekolah_terjangkau bigint, persen_sekolah numeric,
    jml_faskes bigint, faskes_terjangkau bigint, persen_faskes numeric,
    geom geometry)
LANGUAGE sql STABLE AS $$
    WITH a AS (SELECT * FROM fn_akses_fasilitas(p_r, p_moda))
    SELECT k.nama,
           (SELECT COUNT(*) FROM v_halte_unik v
             WHERE ST_Intersects(k.geom, v.geom)
               AND (p_moda = 'Semua'
                    OR (p_moda = 'Suroboyo Bus' AND v.dilayani_sb)
                    OR (p_moda = 'Wira Wiri'    AND v.dilayani_ww))),
           COUNT(*) FILTER (WHERE a.kategori = 'Sekolah'),
           COUNT(*) FILTER (WHERE a.kategori = 'Sekolah' AND a.terjangkau),
           round(100.0 * COUNT(*) FILTER (WHERE a.kategori = 'Sekolah' AND a.terjangkau)
                 / NULLIF(COUNT(*) FILTER (WHERE a.kategori = 'Sekolah'), 0), 1),
           COUNT(*) FILTER (WHERE a.kategori = 'Faskes'),
           COUNT(*) FILTER (WHERE a.kategori = 'Faskes' AND a.terjangkau),
           round(100.0 * COUNT(*) FILTER (WHERE a.kategori = 'Faskes' AND a.terjangkau)
                 / NULLIF(COUNT(*) FILTER (WHERE a.kategori = 'Faskes'), 0), 1),
           ST_SimplifyPreserveTopology(k.geom, 0.0001)
    FROM batas_kecamatan k
    LEFT JOIN a ON a.kecamatan = k.nama
    GROUP BY k.id, k.nama, k.geom
    ORDER BY k.nama;
$$;

ANALYZE;

-- Uji cepat
SELECT kategori, COUNT(*) AS jumlah, COUNT(*) FILTER (WHERE terjangkau) AS terjangkau_500m
FROM fn_akses_fasilitas(500, 'Suroboyo Bus') GROUP BY kategori;

-- -----------------------------------------------------
-- (Opsional, disarankan) Akun database khusus aplikasi
-- yang hanya bisa SELECT. Ganti sandinya, jalankan manual,
-- JANGAN simpan sandi asli di file yang masuk Git.
-- -----------------------------------------------------
-- CREATE ROLE geoportal_app LOGIN PASSWORD 'ganti_sandi_ini';
-- GRANT CONNECT ON DATABASE "Geoportal" TO geoportal_app;
-- GRANT USAGE ON SCHEMA geoportal, public TO geoportal_app;
-- GRANT SELECT ON ALL TABLES IN SCHEMA geoportal TO geoportal_app;
-- GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA geoportal TO geoportal_app;
