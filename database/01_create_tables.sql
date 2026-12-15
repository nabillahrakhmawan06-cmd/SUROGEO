-- =====================================================
-- Mini Geoportal Fasilitas Publik Surabaya
-- Pertanyaan: seberapa terjangkau sekolah dan faskes
-- dari halte Suroboyo Bus?
-- CRS penyimpanan: EPSG:4326
-- =====================================================

CREATE EXTENSION IF NOT EXISTS postgis;

CREATE SCHEMA IF NOT EXISTS geoportal;
SET search_path = geoportal, public;

-- 1. Batas kecamatan (POLYGON) ------------------------
CREATE TABLE IF NOT EXISTS batas_kecamatan (
    id    SERIAL PRIMARY KEY,
    nama  VARCHAR(100) NOT NULL,
    geom  geometry(MultiPolygon, 4326) NOT NULL
);

-- 2. Sekolah (POINT) ----------------------------------
CREATE TABLE IF NOT EXISTS sekolah (
    id      SERIAL PRIMARY KEY,
    osm_id  BIGINT,
    nama    VARCHAR(200),
    jenjang VARCHAR(50),               -- SD / SMP / SMA / dll (jika ada)
    geom    geometry(Point, 4326) NOT NULL
);

-- 3. Fasilitas kesehatan: RS + puskesmas (POINT) ------
CREATE TABLE IF NOT EXISTS faskes (
    id      SERIAL PRIMARY KEY,
    osm_id  BIGINT,
    nama    VARCHAR(200),
    jenis   VARCHAR(50) NOT NULL
            CHECK (jenis IN ('Rumah Sakit', 'Puskesmas')),
    geom    geometry(Point, 4326) NOT NULL
);

-- 4. Halte (POINT) ------------------------------------
-- Satu baris = satu halte pada satu rute.
-- Halte yang dilalui dua rute muncul dua kali,
-- gunakan COUNT(DISTINCT ...) saat menghitung.
CREATE TABLE IF NOT EXISTS halte (
    id         SERIAL PRIMARY KEY,
    nama       VARCHAR(200),
    nama_rute  VARCHAR(200) NOT NULL,
    moda       VARCHAR(50)  NOT NULL
               CHECK (moda IN ('Suroboyo Bus', 'Wira Wiri')),
    geom       geometry(Point, 4326) NOT NULL
);

-- 5. Rute bus (LINESTRING) ----------------------------
CREATE TABLE IF NOT EXISTS rute_bus (
    id         SERIAL PRIMARY KEY,
    nama_rute  VARCHAR(200) NOT NULL,
    moda       VARCHAR(50)  NOT NULL
               CHECK (moda IN ('Suroboyo Bus', 'Wira Wiri')),
    geom       geometry(MultiLineString, 4326) NOT NULL
);

-- =====================================================
-- Index spasial (GiST)
-- =====================================================
CREATE INDEX IF NOT EXISTS idx_kecamatan_geom ON batas_kecamatan USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_sekolah_geom   ON sekolah         USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_faskes_geom    ON faskes          USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_halte_geom     ON halte           USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_rute_geom      ON rute_bus        USING GIST (geom);

-- Index tambahan agar ST_DWithin(geom::geography, ...) memakai index
CREATE INDEX IF NOT EXISTS idx_sekolah_geog ON sekolah USING GIST ((geom::geography));
CREATE INDEX IF NOT EXISTS idx_faskes_geog  ON faskes  USING GIST ((geom::geography));
CREATE INDEX IF NOT EXISTS idx_halte_geog   ON halte   USING GIST ((geom::geography));

-- Index atribut untuk filter/penghubung
CREATE INDEX IF NOT EXISTS idx_halte_rute ON halte    (nama_rute);
CREATE INDEX IF NOT EXISTS idx_rute_nama  ON rute_bus (nama_rute);
