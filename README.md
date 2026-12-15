# Mini Geoportal Fasilitas Publik Surabaya

Tugas Besar **Infrastruktur Informasi Geospasial** — Teknik Geomatika ITS
**Tema A – Fasilitas Publik** · Wilayah studi: **Kota Surabaya**

> **Pertanyaan utama:** seberapa terjangkau sekolah dan fasilitas kesehatan
> dari halte Suroboyo Bus?

Sistem lokal: **PostgreSQL 19 + PostGIS 3.7** → **aplikasi Python (Streamlit + Folium)**
dan **GeoServer (WMS/WFS)** → diuji di **QGIS**.

---

## Struktur folder

```
mini-geoportal/
├─ data/
│  ├─ raw/                 GeoPackage asli (sekolah, faskes, halte, rute, batas kelurahan)
│  ├─ sumber_data.csv      daftar sumber, lisensi, jumlah fitur
│  └─ metadata.csv         ekspor tabel dataset_metadata
├─ database/
│  ├─ 01_create_tables.sql          skema, PK, CHECK, index GiST
│  ├─ 02_import_data.sql            data GeoPackage → schema staging
│  ├─ 03_isi_tabel_final.sql        staging → tabel final (+ filter halte aktif)
│  ├─ 04_analisis_keterjangkauan.sql cek kualitas + view keterjangkauan 500 m
│  ├─ 05_batas_wilayah.sql          kelurahan, kecamatan (dissolve), v_akses_kecamatan
│  ├─ 06_metadata.sql               tabel dataset_metadata (6 dataset)
│  ├─ 07_fungsi_aplikasi.sql        view & fungsi berparameter untuk aplikasi
│  ├─ queries.sql                   query spasial inti (Q1–Q6)
│  └─ backup.dump                   cadangan (dibuat dengan pg_dump, lihat langkah 5)
├─ app/
│  ├─ app.py  db.py  requirements.txt  .env.example
├─ geoserver/
│  ├─ panduan_layanan.md            langkah publish WMS/WFS + uji QGIS
│  └─ sld/                          6 gaya SLD
├─ docs/
│  ├─ arsitektur_dan_erd.md         diagram arsitektur + ERD (Mermaid)
│  └─ persona_user_story.md         persona, user story, proses bisnis
└─ README.md
```

## Prasyarat

| Perangkat | Versi | Catatan |
|---|---|---|
| PostgreSQL + PostGIS | 19 + 3.7 | ingat sandi `postgres` dan **port** (5432/5433) |
| Python | 3.12 (≥ 3.10) | centang *Add python.exe to PATH* |
| VS Code | terbaru | extension **Python** (Microsoft) |
| Java (Temurin) | 17 atau 21 | untuk GeoServer |
| GeoServer | stabil terbaru | |
| QGIS | LTR | uji klien WMS/WFS |

---

## Langkah 1 — Database

1. pgAdmin → buat database **`Geoportal`** di server PostgreSQL 19.
2. Buka *Query Tool* di database `Geoportal`, lalu jalankan berurutan
   (*Open File* → **F5**):

   `01` → `02` → `03` → `04` → `05` → `06` → `07`

   Semua skrip aman dijalankan ulang. Titik periksa setelah `07`:

   | Tabel | Jumlah |
   |---|---|
   | batas_kelurahan / batas_kecamatan | 154 / 31 |
   | sekolah / faskes | 1.061 / 168 |
   | halte (lokasi unik) / rute_bus | 893 / 16 |
   | dataset_metadata | 6 |

3. Coba `database/queries.sql` blok demi blok.

## Langkah 2 — Aplikasi (VS Code)

1. VS Code → *File → Open Folder* → pilih folder `mini-geoportal`.
2. Buka terminal (**Ctrl + `**) lalu:

   ```bat
   cd app
   python -m venv .venv
   .venv\Scripts\activate
   python -m pip install -r requirements.txt
   copy .env.example .env
   ```

   Bila `activate` ditolak PowerShell, jalankan sekali:
   `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, atau pakai terminal *Command Prompt*.

3. Buka `app/.env`, isi **PGPORT** (5432/5433) dan **PGPASSWORD**.
4. Jalankan:

   ```bat
   python -m streamlit run app.py
   ```

   Browser terbuka di <http://localhost:8501>. Hentikan dengan **Ctrl + C**.

### Isi aplikasi

| Tab | Fungsi geoportal | SQL/PostGIS |
|---|---|---|
| Peta & Filter | map viewer, filter kecamatan & jenis, popup, statistik, unduh | `ST_Intersects` |
| Keterjangkauan Halte | analisis radius halte → fasilitas, grafik, daftar prioritas, unduh | `fn_akses_fasilitas` (KNN `<->`, `ST_DWithin`) |
| Radius Layanan | klik peta → fasilitas & halte dalam radius | `fn_fasilitas_dalam_radius` (`ST_DWithin`) |
| Ringkasan Kecamatan | peta tematik % terjangkau per kecamatan | `fn_ringkasan_kecamatan` |
| Katalog Metadata | daftar & detail metadata, unduh metadata dan data | `dataset_metadata` |
| Tentang | tujuan, pengguna, metode, keterbatasan, atribusi | – |

Setiap tab punya panel **"SQL yang dijalankan di PostGIS"** sebagai bukti bahwa angka
berasal dari query. Semua nilai dari pengguna dikirim sebagai **parameter**
(bukan disambung ke teks SQL). Hasil query di-cache 10 menit; bila data di database
diubah, pakai menu ⋮ → *Clear cache*.

## Langkah 3 — GeoServer (WMS/WFS)

Ikuti `geoserver/panduan_layanan.md`: workspace `geoportal_sby`, store PostGIS
(schema `geoportal`), publish 7 layer, unggah gaya SLD, uji request di browser.

## Langkah 4 — Uji klien di QGIS

Tambahkan WMS dan WFS dari `http://localhost:8080/geoserver/geoportal_sby/ows`,
pakai *Identify* dan *Attribute Table*, simpan tangkapan layar
(checklist di `geoserver/panduan_layanan.md` bagian 9).

## Langkah 5 — Cadangan dan uji pulih

Sesuaikan versi folder dan port:

```bat
"C:\Program Files\PostgreSQL\19\bin\pg_dump" -h localhost -p 5433 -U postgres -Fc -f database\backup.dump Geoportal

"C:\Program Files\PostgreSQL\19\bin\createdb" -h localhost -p 5433 -U postgres uji_pulih
"C:\Program Files\PostgreSQL\19\bin\psql" -h localhost -p 5433 -U postgres -d uji_pulih -c "CREATE EXTENSION postgis;"
"C:\Program Files\PostgreSQL\19\bin\pg_restore" -h localhost -p 5433 -U postgres -d uji_pulih --no-owner --no-privileges database\backup.dump
```

---

## Pemenuhan 8 syarat wajib

| # | Syarat | Bukti di proyek |
|---|---|---|
| 01 | ≥ 4 tabel spasial + PK + GiST | 6 tabel spasial (`01`, `05`), semua `SERIAL PRIMARY KEY` + index GiST |
| 02 | ≥ 3 query spasial (intersection/proximity) | `queries.sql`: Q1 `ST_Intersects`, Q2 `ST_DWithin`, Q3 KNN `<->`, Q4 `ST_Buffer`+`ST_Intersection`+`ST_Area` |
| 03 | Peta, filter wilayah, popup, statistik | tab Peta & Filter, Keterjangkauan, Ringkasan |
| 04 | Hasil filter dari query PostGIS | query berparameter + panel SQL di setiap tab |
| 05 | Metadata ≥ 4 dataset | tabel `dataset_metadata` (6 dataset) + tab Katalog + `data/metadata.csv` |
| 06 | ≥ 1 layer PostGIS di GeoServer | 7 layer di workspace `geoportal_sby` |
| 07 | Layanan dibuka dari QGIS | checklist + screenshot (panduan bagian 8–9) |
| 08 | Reproduksi | skrip SQL berurutan, `requirements.txt`, `.env.example`, README ini, `backup.dump` |

## Metode singkat

- **Halte aktif**: dari 1.021 halte OSM, hanya yang berjarak ≤ 20 m dari 16 jalur rute
  (893 lokasi; 244 dilayani Suroboyo Bus).
- **Keterjangkauan**: fasilitas terjangkau bila jarak garis lurus ke halte terdekat
  ≤ radius (bawaan 500 m), dihitung dengan tipe `geography` (meter).
- **CRS**: penyimpanan EPSG:4326; jarak via `geography`; luas via EPSG:32749.

## Keterbatasan

- OSM tidak dijamin lengkap; sekolah/faskes diwakili titik.
- Jarak adalah garis lurus, bukan rute jalan kaki di jaringan jalan.
- Halte nonaktif yang masih di pinggir rute mungkin ikut terhitung; rute perlu
  dicocokkan dengan data Dishub/GOBIS terbaru.
- Faskes hanya rumah sakit dan puskesmas (klinik swasta dikeluarkan).

## Keamanan

- Kredensial hanya di `app/.env` (masuk `.gitignore`), **jangan di-commit**.
- Ganti sandi admin GeoServer bawaan.
- Disarankan akun database khusus aplikasi yang hanya `SELECT` (contoh di `07_fungsi_aplikasi.sql`).
- Port PostgreSQL tidak dibuka ke internet; demo dijalankan lokal.

## Lisensi dan atribusi data

- © OpenStreetMap contributors — ODbL 1.0 (sekolah, faskes, halte)
- Badan Informasi Geospasial — batas kelurahan (TASWIL 2023)
- Repositori Transum-Surabaya — jalur rute (**periksa lisensinya**)

## Anggota kelompok

| Nama | NRP | Bagian yang dijelaskan saat demo |
|---|---|---|
| | | Data & metadata |
| | | Database & query spasial |
| | | Aplikasi |
| | | GeoServer & uji QGIS |
