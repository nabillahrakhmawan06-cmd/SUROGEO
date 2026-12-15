-- =====================================================
-- 03_isi_tabel_final.sql
-- Memindahkan data dari schema 'staging' ke tabel final
-- di schema 'geoportal'. Aman dijalankan ulang: isi tabel
-- dikosongkan dulu (TRUNCATE) lalu diisi lagi.
-- Jalankan SETELAH 02_import_data.sql.
-- =====================================================

SET search_path = geoportal, public;

BEGIN;

TRUNCATE rute_bus, halte, sekolah, faskes RESTART IDENTITY;

-- -----------------------------------------------------
-- 1. Rute bus (16 rute)
--    Geometri asli punya nilai Z -> dibuang (ST_Force2D).
--    Moda dibaca dari nama layer: Bus_Suroboyo_* / WiraWiri_*
-- -----------------------------------------------------
INSERT INTO rute_bus (nama_rute, moda, geom)
SELECT
    replace(route_id, '_', ' '),
    CASE WHEN sumber_layer ILIKE 'Bus_Suroboyo%' THEN 'Suroboyo Bus'
         WHEN sumber_layer ILIKE 'WiraWiri%'     THEN 'Wira Wiri' END,
    ST_Multi(ST_Force2D(geom))
FROM staging.rute_raw;

-- -----------------------------------------------------
-- 2. Halte
--    Data OSM tidak mencatat rute untuk sebagian besar halte,
--    jadi rute ditentukan secara spasial: halte dianggap dilalui
--    sebuah rute jika jaraknya <= 20 m dari garis rute.
--    Halte yang tidak dekat rute mana pun tidak dimasukkan.
--    (Ubah angka 20 di bawah jika ingin toleransi lain.)
-- -----------------------------------------------------
INSERT INTO halte (nama, nama_rute, moda, geom)
SELECT
    NULLIF(trim(h.nama), ''),
    r.nama_rute,
    r.moda,
    h.geom
FROM staging.halte_raw h
JOIN rute_bus r
  ON ST_DWithin(h.geom::geography, r.geom::geography, 20)
ORDER BY r.id, h.osm_ref;

-- -----------------------------------------------------
-- 3. Sekolah
--    Jenjang dari tag school:type_idn; jika kosong,
--    ditebak dari awal nama (SD/MI, SMP/MTs, SMA/SMK/MA).
-- -----------------------------------------------------
INSERT INTO sekolah (osm_id, nama, jenjang, geom)
SELECT
    split_part(osm_ref, '/', 2)::bigint,
    NULLIF(trim(nama), ''),
    CASE
        WHEN tipe_sekolah IS NOT NULL THEN
            replace(replace(replace(replace(upper(tipe_sekolah),
                    ',', '/'), 'SMA', 'SMA/SMK'), 'SMA/SMK/SMK', 'SMA/SMK'), ' ', '')
        WHEN nama ~* '^\s*(SDN?|MI|MIN)\M'                 THEN 'SD'
        WHEN nama ~* '^\s*(SMPN?|MTS|MTSN)\M'              THEN 'SMP'
        WHEN nama ~* '^\s*(SMAN?|SMKN?|MA|MAN)\M'          THEN 'SMA/SMK'
        ELSE 'Lainnya'
    END,
    geom
FROM staging.sekolah_raw;

-- -----------------------------------------------------
-- 4. Faskes
--    Layer "PUSKESMAS" di file asli juga berisi klinik swasta,
--    posyandu, laboratorium, dll. Supaya kolom 'jenis' benar,
--    yang dimasukkan hanya:
--      - Rumah Sakit : semua fitur di layer RUMAH SAKIT
--      - Puskesmas   : fitur yang namanya mengandung
--                      "Puskesmas" / "PKM"
--    Fitur lain (klinik, posyandu, dll.) tidak dimasukkan.
-- -----------------------------------------------------
INSERT INTO faskes (osm_id, nama, jenis, geom)
SELECT
    split_part(osm_ref, '/', 2)::bigint,
    NULLIF(trim(nama), ''),
    CASE WHEN kategori = 'RUMAH SAKIT' THEN 'Rumah Sakit' ELSE 'Puskesmas' END,
    geom
FROM staging.faskes_raw
WHERE kategori = 'RUMAH SAKIT'
   OR nama ~* '(puskesmas|\mpkm\M)';

-- -----------------------------------------------------
-- 5. Koreksi manual
--    Satu halte (OSM node/10790967568, rute PNR-Balai Kota)
--    tidak bernama di OSM. Diberi nama berdasarkan halte
--    pasangannya yang berseberangan (Pakis Gunung A, ±84 m).
-- -----------------------------------------------------
UPDATE halte
SET nama = 'Pakis Gunung B'
WHERE nama IS NULL AND nama_rute = 'PNR-Balai Kota';

COMMIT;

-- Ringkasan isi tabel
SELECT 'rute_bus' AS tabel, COUNT(*) AS jumlah FROM rute_bus
UNION ALL SELECT 'halte (baris halte-rute)', COUNT(*) FROM halte
UNION ALL SELECT 'halte (lokasi unik)', COUNT(DISTINCT geom) FROM halte
UNION ALL SELECT 'sekolah', COUNT(*) FROM sekolah
UNION ALL SELECT 'faskes', COUNT(*) FROM faskes
UNION ALL SELECT 'batas_kecamatan', COUNT(*) FROM batas_kecamatan;
