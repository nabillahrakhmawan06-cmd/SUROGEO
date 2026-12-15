# SUROGEO: Mini Geoportal Fasilitas Publik Surabaya

SUROGEO menganalisis seberapa terjangkau sekolah dan fasilitas kesehatan di Kota Surabaya dari halte Suroboyo Bus dan Wira Wiri. Data disimpan di **PostgreSQL/PostGIS**, ditampilkan melalui aplikasi web **Python (Streamlit dan Folium)**, dan dipublikasikan sebagai layanan **WMS/WFS** melalui **GeoServer**.

---

## Struktur Folder

```
mini-geoportal/
├─ app/
│  ├─ app.py              aplikasi web Streamlit
│  ├─ db.py               koneksi ke PostGIS
│  ├─ uji_kinerja.py      skrip uji waktu respons
│  ├─ requirements.txt    daftar library Python
│  └─ .env.example        contoh pengaturan koneksi database
├─ data/
│  ├─ raw/                data GeoPackage asli
│  ├─ sumber_data.csv     sumber dan lisensi data
│  └─ metadata.csv        ekspor tabel dataset_metadata
├─ database/
│  ├─ 01–07_*.sql         skrip pembuatan tabel, impor, analisis, dan fungsi
│  └─ queries.sql         query spasial inti (Q1–Q6)
├─ geoserver/
│  ├─ panduan_layanan.md  langkah publikasi WMS/WFS
│  └─ sld/                gaya tampilan layer
├─ docs/                  arsitektur, ERD, persona, dan user story
└─ README.md
```

## Perangkat yang Digunakan

| Perangkat | Versi |
|---|---|
| PostgreSQL + PostGIS | 19 + 3.7 |
| Python | 3.14 |
| Java (Temurin) | 21 |
| GeoServer | 3.0.2 |
| QGIS | LTR |

---

## Cara Menjalankan

### 1. Database

1. Di pgAdmin, buat database **`Geoportal`** pada server PostgreSQL 19.
2. Buka **Query Tool**, lalu jalankan skrip di folder `database` secara berurutan: `01` sampai `07`.
3. Setelah selesai, database berisi 154 kelurahan, 31 kecamatan, 1.061 sekolah, 168 fasilitas kesehatan, 893 lokasi halte, dan 16 rute bus.

### 2. Aplikasi

Buka folder proyek di VS Code, lalu jalankan di terminal:

```powershell
cd app
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env
```

Buka file `app/.env`, isi **PGPORT** dan **PGPASSWORD** sesuai komputer Anda, lalu jalankan:

```powershell
streamlit run app.py
```

Aplikasi terbuka di <http://localhost:8501>.

### 3. GeoServer

Jalankan `C:\geoserver\bin\startup.bat`, lalu ikuti `geoserver/panduan_layanan.md` untuk membuat workspace `geoportal_sby` dan mempublikasikan layer. Layanan dapat diuji di QGIS melalui alamat:

```
http://localhost:8080/geoserver/geoportal_sby/ows
```

---

## Fitur Aplikasi

| Tab | Fungsi |
|---|---|
| Peta & Filter | Menampilkan peta fasilitas, filter kecamatan dan jenis, serta unduh data |
| Keterjangkauan Halte | Menghitung fasilitas yang terjangkau dari halte dalam radius tertentu |
| Radius Layanan | Mencari fasilitas dan halte di sekitar titik yang diklik |
| Ringkasan Kecamatan | Menampilkan persentase keterjangkauan per kecamatan |
| Katalog Metadata | Menampilkan metadata setiap dataset |
| Tentang | Tujuan, metode, keterbatasan, dan atribusi data |

Setiap tab menampilkan query SQL yang dijalankan di PostGIS.

---

## Sumber dan Lisensi Data

- Sekolah, fasilitas kesehatan, dan halte: © OpenStreetMap contributors, lisensi ODbL 1.0
- Batas kelurahan: Badan Informasi Geospasial (2023)
- Rute bus: repositori Hazidien/Transum-Surabaya, digunakan dengan izin pemilik
