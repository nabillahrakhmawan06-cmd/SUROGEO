# Arsitektur dan ERD — Mini Geoportal Fasilitas Publik Surabaya

## 1. Arsitektur sistem

Tiga lapis (presentasi – logika & layanan – data), dua jalur keluar dari database yang sama.

```mermaid
flowchart TB
    subgraph SUMBER["Sumber data terbuka"]
        OSM["OpenStreetMap<br/>sekolah · faskes · halte"]
        BIG["BIG / Ina-Geoportal<br/>batas kelurahan"]
        TRN["Transum-Surabaya<br/>jalur rute"]
    end
    subgraph PREP["Persiapan & validasi"]
        QGIS1["QGIS · GeoPackage<br/>cek CRS, geometri, atribut"]
    end
    subgraph DATA["Lapis data"]
        PG[("PostgreSQL 19 + PostGIS 3.7<br/>schema geoportal<br/>6 tabel · 5 view · 3 fungsi<br/>dataset_metadata")]
    end
    subgraph LOGIKA["Lapis logika & layanan"]
        APP["Aplikasi Python<br/>Streamlit + Folium<br/>query berparameter"]
        GS["GeoServer<br/>WMS · WFS · SLD"]
    end
    subgraph PENGGUNA["Lapis presentasi / pengguna"]
        BR["Browser<br/>localhost:8501"]
        QG["QGIS / aplikasi lain<br/>klien OGC"]
    end
    OSM --> QGIS1
    BIG --> QGIS1
    TRN --> QGIS1
    QGIS1 -->|"SQL import (02, 05)"| PG
    PG -->|"SQLAlchemy + psycopg"| APP
    PG -->|"store PostGIS"| GS
    APP --> BR
    GS -->|"WMS/WFS"| QG
    GS -.->|"endpoint dicatat di metadata"| PG
```

## 2. ERD (schema `geoportal`)

Relasi antar tabel bersifat **spasial** (ST_Intersects / ST_DWithin), kecuali
`batas_kelurahan.kecamatan → batas_kecamatan.nama` dan `halte.nama_rute → rute_bus.nama_rute`.

```mermaid
erDiagram
    DATASET_METADATA {
        varchar dataset_id PK
        varchar nama_tabel UK
        varchar judul
        varchar produsen
        int tahun_data
        int crs_epsg
        varchar lisensi
        varchar layanan_wms
        varchar layanan_wfs
    }
    BATAS_KECAMATAN {
        serial id PK
        varchar nama
        geometry geom "MultiPolygon 4326"
    }
    BATAS_KELURAHAN {
        serial id PK
        varchar kode
        varchar nama
        varchar kecamatan
        numeric luas_ha
        geometry geom "MultiPolygon 4326"
    }
    SEKOLAH {
        serial id PK
        bigint osm_id
        varchar nama
        varchar jenjang
        geometry geom "Point 4326"
    }
    FASKES {
        serial id PK
        bigint osm_id
        varchar nama
        varchar jenis "Rumah Sakit | Puskesmas"
        geometry geom "Point 4326"
    }
    RUTE_BUS {
        serial id PK
        varchar nama_rute
        varchar moda "Suroboyo Bus | Wira Wiri"
        geometry geom "MultiLineString 4326"
    }
    HALTE {
        serial id PK
        varchar nama
        varchar nama_rute
        varchar moda
        geometry geom "Point 4326"
    }
    BATAS_KECAMATAN ||--|{ BATAS_KELURAHAN : "nama = kecamatan (dissolve)"
    RUTE_BUS ||--|{ HALTE : "nama_rute (ST_DWithin 20 m)"
    BATAS_KECAMATAN ||--o{ SEKOLAH : "ST_Intersects"
    BATAS_KECAMATAN ||--o{ FASKES : "ST_Intersects"
    HALTE ||--o{ SEKOLAH : "ST_DWithin r meter"
    HALTE ||--o{ FASKES : "ST_DWithin r meter"
    DATASET_METADATA ||--|| SEKOLAH : "nama_tabel"
```

Semua kolom `geom` memiliki **index GiST**; tabel titik juga punya index GiST
pada ekspresi `(geom::geography)` agar `ST_DWithin` dalam meter memakai index.

## 3. Objek database untuk aplikasi dan layanan

| Objek | Jenis | Dipakai oleh |
|---|---|---|
| `v_halte_unik` | view | aplikasi, GeoServer (layer `halte`) |
| `v_fasilitas` | view | aplikasi (filter kecamatan/jenis) |
| `v_sekolah_akses`, `v_faskes_akses` | view | analisis 500 m (file 04) |
| `v_akses_kecamatan` | view | GeoServer (layer `akses_kecamatan`) |
| `fn_akses_fasilitas(r, moda)` | fungsi | tab Keterjangkauan Halte |
| `fn_fasilitas_dalam_radius(lon, lat, r)` | fungsi | tab Radius Layanan |
| `fn_ringkasan_kecamatan(r, moda)` | fungsi | tab Ringkasan Kecamatan |

## 4. Keputusan teknis: CRS

Data disimpan dalam **EPSG:4326** (sama dengan sumber OSM/BIG dan siap untuk peta web).
Semua jarak dan radius dihitung dengan tipe **geography** (`geom::geography`) sehingga
hasilnya dalam **meter** tanpa perlu reproyeksi; index GiST dibuat pada ekspresi
`(geom::geography)`. Untuk perhitungan **luas** (query Q4), geometri diubah sementara ke
**EPSG:32749** (UTM 49S) dengan `ST_Transform`, sesuai saran materi Minggu 11.
