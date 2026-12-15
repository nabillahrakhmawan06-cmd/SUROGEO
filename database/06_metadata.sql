-- =====================================================
-- 06_metadata.sql
-- Katalog metadata dataset (syarat 05: >= 4 dataset dengan
-- sumber, tahun, CRS, lisensi). Elemen mengikuti padanan
-- ISO 19115 / SNI 8843 pada materi Minggu 13.
-- Aman dijalankan ulang.
-- =====================================================

SET search_path = geoportal, public;

CREATE TABLE IF NOT EXISTS dataset_metadata (
    dataset_id        VARCHAR(10) PRIMARY KEY,
    nama_tabel        VARCHAR(100) NOT NULL UNIQUE,
    judul             VARCHAR(200) NOT NULL,
    abstrak           TEXT NOT NULL,
    kata_kunci        VARCHAR(300),
    produsen          VARCHAR(200) NOT NULL,
    kontak            VARCHAR(200),
    sumber_url        VARCHAR(300),
    tahun_data        INTEGER NOT NULL,
    tanggal_akses     DATE,
    crs_epsg          INTEGER NOT NULL,
    tipe_geometri     VARCHAR(30) NOT NULL,
    skala_resolusi    VARCHAR(100),
    jumlah_fitur      INTEGER,
    kualitas_catatan  TEXT,
    lisensi           VARCHAR(200) NOT NULL,
    atribusi          VARCHAR(300) NOT NULL,
    layanan_wms       VARCHAR(300),
    layanan_wfs       VARCHAR(300)
);

TRUNCATE dataset_metadata;

INSERT INTO dataset_metadata
(dataset_id, nama_tabel, judul, abstrak, kata_kunci, produsen, kontak, sumber_url,
 tahun_data, tanggal_akses, crs_epsg, tipe_geometri, skala_resolusi, kualitas_catatan,
 lisensi, atribusi)
VALUES
('DS01', 'batas_kelurahan',
 'Batas Administrasi Kelurahan Kota Surabaya',
 'Poligon batas 154 kelurahan di Kota Surabaya beserta nama kecamatan. Dipakai sebagai unit wilayah untuk filter dan ringkasan.',
 'batas administrasi, kelurahan, Surabaya',
 'Badan Informasi Geospasial (BIG); data batas dari Pemerintah Daerah',
 'Pengelola mini geoportal (lihat README)',
 'https://tanahair.indonesia.go.id',
 2023, NULL, 4326, 'MultiPolygon', 'Skala 1:10.000 (TASWIL 2023, SRGI 2013)',
 'Batas indikatif untuk analisis, bukan dokumen penegasan batas resmi. Satu nama kelurahan muncul di dua kecamatan berbeda.',
 'Ketentuan penggunaan data BIG / Ina-Geoportal',
 'Sumber: Badan Informasi Geospasial (BIG)'),

('DS02', 'batas_kecamatan',
 'Batas Administrasi Kecamatan Kota Surabaya',
 'Poligon 31 kecamatan Kota Surabaya hasil penggabungan (dissolve) batas kelurahan DS01. Dipakai untuk filter wilayah dan peta tematik keterjangkauan.',
 'batas administrasi, kecamatan, Surabaya',
 'Turunan dari DS01 (BIG), diolah pengelola mini geoportal',
 'Pengelola mini geoportal (lihat README)',
 'https://tanahair.indonesia.go.id',
 2023, NULL, 4326, 'MultiPolygon', 'Skala 1:10.000 (turunan DS01)',
 'Hasil ST_Union per kecamatan dari DS01; geometri divalidasi dengan ST_MakeValid.',
 'Ketentuan penggunaan data BIG / Ina-Geoportal',
 'Sumber: Badan Informasi Geospasial (BIG), diolah'),

('DS03', 'sekolah',
 'Sekolah di Kota Surabaya',
 'Titik sekolah (SD, SMP, SMA/SMK, dan lainnya) dari OpenStreetMap. Bangunan/area sekolah diwakili titik pusatnya.',
 'pendidikan, sekolah, fasilitas publik, OpenStreetMap',
 'Kontributor OpenStreetMap',
 'Pengelola mini geoportal (lihat README)',
 'https://www.openstreetmap.org',
 2026, NULL, 4326, 'Point', 'Data OSM (akurasi bervariasi per kontributor)',
 'Jenjang dari tag school:type_idn; 151 sekolah tanpa tag ditebak dari awal nama, sisanya "Lainnya". Kelengkapan OSM tidak dijamin.',
 'Open Database License (ODbL) 1.0',
 '© OpenStreetMap contributors'),

('DS04', 'faskes',
 'Fasilitas Kesehatan (Rumah Sakit dan Puskesmas) Kota Surabaya',
 'Titik rumah sakit dan puskesmas dari OpenStreetMap. Klinik, posyandu, dan laboratorium tidak dimasukkan.',
 'kesehatan, rumah sakit, puskesmas, fasilitas publik, OpenStreetMap',
 'Kontributor OpenStreetMap',
 'Pengelola mini geoportal (lihat README)',
 'https://www.openstreetmap.org',
 2026, NULL, 4326, 'Point', 'Data OSM (akurasi bervariasi per kontributor)',
 'Dari 405 fitur, hanya 71 rumah sakit dan 97 fitur bernama Puskesmas/PKM yang dipakai; 237 klinik/posyandu/lab dikeluarkan.',
 'Open Database License (ODbL) 1.0',
 '© OpenStreetMap contributors'),

('DS05', 'halte',
 'Halte Suroboyo Bus dan Wira Wiri Kota Surabaya',
 'Titik halte aktif. Satu baris = satu halte pada satu rute; halte yang dilewati beberapa rute muncul lebih dari sekali.',
 'transportasi, halte, Suroboyo Bus, Wira Wiri, OpenStreetMap',
 'Kontributor OpenStreetMap; rute ditentukan secara spasial oleh pengelola',
 'Pengelola mini geoportal (lihat README)',
 'https://www.openstreetmap.org',
 2026, NULL, 4326, 'Point', 'Data OSM (akurasi bervariasi per kontributor)',
 'Dari 1.021 halte OSM, 893 lokasi berjarak <= 20 m dari jalur rute (dianggap aktif). Halte nonaktif yang masih di pinggir rute mungkin ikut terhitung.',
 'Open Database License (ODbL) 1.0',
 '© OpenStreetMap contributors'),

('DS06', 'rute_bus',
 'Jalur Rute Suroboyo Bus dan Wira Wiri',
 'Garis jalur 16 rute (5 Suroboyo Bus, 11 Wira Wiri) di Kota Surabaya.',
 'transportasi, rute bus, Suroboyo Bus, Wira Wiri',
 'Repositori Transum-Surabaya (GitHub)',
 'Pengelola mini geoportal (lihat README)',
 'https://github.com (repositori Transum-Surabaya)',
 2026, NULL, 4326, 'MultiLineString', 'Digitasi jalur (resolusi tidak dinyatakan sumber)',
 'Nilai Z dibuang (ST_Force2D). Kesesuaian dengan rute operasional terbaru perlu dicek ke Dishub/GOBIS.',
 'PERIKSA: sesuaikan dengan lisensi repositori sumber',
 'Sumber: repositori Transum-Surabaya');

-- Jumlah fitur diisi otomatis dari tabel
UPDATE dataset_metadata m SET jumlah_fitur = x.n
FROM (
    SELECT 'batas_kelurahan' t, COUNT(*) n FROM batas_kelurahan
    UNION ALL SELECT 'batas_kecamatan', COUNT(*) FROM batas_kecamatan
    UNION ALL SELECT 'sekolah', COUNT(*) FROM sekolah
    UNION ALL SELECT 'faskes', COUNT(*) FROM faskes
    UNION ALL SELECT 'halte', COUNT(DISTINCT geom) FROM halte
    UNION ALL SELECT 'rute_bus', COUNT(*) FROM rute_bus
) x
WHERE m.nama_tabel = x.t;

-- Endpoint layanan GeoServer (sesuaikan workspace/port bila berbeda)
UPDATE dataset_metadata SET
    layanan_wms = 'http://localhost:8080/geoserver/geoportal_sby/wms?service=WMS&request=GetCapabilities',
    layanan_wfs = 'http://localhost:8080/geoserver/geoportal_sby/wfs?service=WFS&request=GetCapabilities';

SELECT dataset_id, nama_tabel, tahun_data, crs_epsg, jumlah_fitur, lisensi
FROM dataset_metadata ORDER BY dataset_id;
