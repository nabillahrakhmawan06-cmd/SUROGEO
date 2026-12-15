# Panduan Layanan OGC (GeoServer) — Mini Geoportal Fasilitas Publik Surabaya

Panduan ini menerbitkan tabel/view PostGIS (database `Geoportal`, schema `geoportal`)
sebagai **WMS** dan **WFS** di GeoServer, lalu mengujinya dari **QGIS**
(syarat 06 dan 07).

> Sesuaikan **port PostgreSQL** (5432 atau 5433) dan **port GeoServer** (8080)
> dengan komputer Anda.

---

## 0. Menjalankan GeoServer

1. Pastikan Java 17/21 terpasang (`java -version`).
2. Jalankan GeoServer:
   - versi *Platform Independent Binary*: `cd C:\geoserver\bin` lalu `startup.bat`
     (biarkan jendela tetap terbuka sampai muncul *Started Server*), atau
   - versi installer/service: cukup pastikan service GeoServer berjalan.
3. Buka <http://localhost:8080/geoserver/web>, login `admin` / `geoserver`.
4. **Segera ganti sandi admin**: *Security → Users, Groups, Roles → Users → admin*.

## 1. Workspace

*Data → Workspaces → Add new workspace*

| Isian | Nilai |
|---|---|
| Name | `geoportal_sby` |
| Namespace URI | `http://iig.its.ac.id/geoportal-sby` |

Centang *Default Workspace* bila mau, lalu **Save**.

## 2. Store PostGIS

*Data → Stores → Add new Store → PostGIS*

| Isian | Nilai |
|---|---|
| Workspace | `geoportal_sby` |
| Data Source Name | `postgis_geoportal` |
| host | `localhost` |
| port | `5432` atau `5433` (port server PostgreSQL 19 Anda) |
| database | `Geoportal` |
| schema | `geoportal` |
| user / passwd | `postgres` / sandi PostgreSQL |
| Expose primary keys | centang |

**Save** → halaman *New Layer* menampilkan daftar tabel dan view.

## 3. Publish layer

Klik **Publish** untuk setiap baris di bawah. Di tab **Data**:

- isi **Name** sesuai kolom *Nama layer*,
- **Declared SRS**: `EPSG:4326`,
- klik **Compute from data** lalu **Compute from native bounds**,
- **Save**.

| Tabel / view PostGIS | Nama layer | Gaya (SLD) |
|---|---|---|
| `batas_kecamatan` | `batas_kecamatan` | `batas_kecamatan.sld` |
| `batas_kelurahan` | `batas_kelurahan` | (bawaan polygon) |
| `sekolah` | `sekolah` | `sekolah.sld` |
| `faskes` | `faskes` | `faskes.sld` |
| `rute_bus` | `rute_bus` | `rute_bus.sld` |
| `v_halte_unik` | `halte` | `halte.sld` |
| `v_akses_kecamatan` | `akses_kecamatan` | `akses_kecamatan.sld` |

> Jangan publish tabel `halte` mentah (1 baris per halte-rute); pakai view
> `v_halte_unik` agar satu halte = satu titik.

## 4. Gaya SLD

Untuk setiap file di folder `geoserver/sld/`:

1. *Data → Styles → Add a new style*, workspace `geoportal_sby`.
2. *Upload a style file* → pilih file `.sld` → **Upload** → **Validate** → **Save**.
3. Buka layer terkait → tab **Publishing** → **Default Style** = gaya tadi → **Save**.

Cek hasilnya di *Data → Layer Preview → OpenLayers*.

## 5. Layer group (opsional)

*Data → Layer Groups → Add new layer group* bernama `peta_fasilitas` berisi
(urutan bawah → atas): `batas_kecamatan`, `rute_bus`, `halte`, `sekolah`, `faskes`.

## 6. SQL View berparameter (opsional, materi Minggu 14)

*Layers → Add a new layer → postgis_geoportal → Configure new SQL view*

- View Name: `faskes_per_jenis`
- SQL statement:

  ```sql
  SELECT id, nama, jenis, geom FROM geoportal.faskes WHERE jenis = '%jenis%'
  ```

- **Guess parameters from SQL** → Default value `Puskesmas`,
  Validation regular expression `^[A-Za-z ]+$`.
- **Refresh** atribut → `geom` = Point, SRID 4326 → centang `id` sebagai identifier → Save & Publish.
- Uji: tambahkan `&viewparams=jenis:Rumah%20Sakit` pada URL GetMap/GetFeature.
  Isian berbahaya seperti `jenis:x';DROP TABLE sekolah;--` harus **ditolak** oleh regex.

## 7. Request OGC untuk diuji di browser

Ganti `8080` bila port GeoServer berbeda. Satu baris, tanpa spasi.

**GetCapabilities (WMS)**

```
http://localhost:8080/geoserver/geoportal_sby/ows?service=WMS&version=1.3.0&request=GetCapabilities
```

**GetMap** (WMS 1.3.0 + EPSG:4326 → bbox ditulis *lintang dulu*)

```
http://localhost:8080/geoserver/geoportal_sby/wms?service=WMS&version=1.3.0&request=GetMap&layers=geoportal_sby:batas_kecamatan,geoportal_sby:rute_bus,geoportal_sby:halte&styles=&crs=EPSG:4326&bbox=-7.36,112.59,-7.19,112.82&width=900&height=670&format=image/png
```

**GetMap dengan filter CQL**

```
...&layers=geoportal_sby:faskes&CQL_FILTER=jenis='Puskesmas'
```

**WFS GetFeature (GeoJSON) dengan filter**

```
http://localhost:8080/geoserver/geoportal_sby/ows?service=WFS&version=2.0.0&request=GetFeature&typeNames=geoportal_sby:sekolah&outputFormat=application/json&CQL_FILTER=jenjang='SMP'&count=50
```

**DescribeFeatureType**

```
http://localhost:8080/geoserver/geoportal_sby/ows?service=WFS&version=2.0.0&request=DescribeFeatureType&typeNames=geoportal_sby:faskes
```

## 8. Uji klien — QGIS (syarat 07)

1. *Layer → Data Source Manager → WMS/WMTS → New*
   URL `http://localhost:8080/geoserver/geoportal_sby/ows` → **Connect** →
   tambahkan `batas_kecamatan` dan `akses_kecamatan`.
2. Tab **WFS / OGC API – Features → New** dengan URL yang sama → tambahkan `sekolah` dan `faskes`.
3. Pakai alat **Identify** pada satu sekolah (sekali di layer WMS, sekali di layer WFS),
   lalu buka **Attribute Table** layer WFS.
4. Bila fitur WFS tidak muncul: klik kanan layer → *Zoom to Layer*.
5. Simpan tangkapan layar sebagai bukti.

## 9. Checklist uji layanan

| Operasi | Browser | QGIS | Bukti (screenshot/URL) |
|---|---|---|---|
| WMS GetCapabilities | ☐ | ☐ | |
| WMS GetMap | ☐ | ☐ | |
| WMS GetFeatureInfo (Identify) | – | ☐ | |
| WFS DescribeFeatureType | ☐ | ☐ | |
| WFS GetFeature | ☐ | ☐ | |
| Filter CQL | ☐ | ☐ | |
| SQL View `viewparams` | ☐ | – | |

## 10. Catat endpoint di metadata

`database/06_metadata.sql` sudah mengisi kolom `layanan_wms` dan `layanan_wfs`
dengan workspace `geoportal_sby` di port 8080. Bila berbeda, jalankan:

```sql
UPDATE geoportal.dataset_metadata SET
  layanan_wms = 'http://localhost:PORT/geoserver/WORKSPACE/wms?service=WMS&request=GetCapabilities',
  layanan_wfs = 'http://localhost:PORT/geoserver/WORKSPACE/wfs?service=WFS&request=GetCapabilities';
```

## Masalah umum

| Gejala | Solusi |
|---|---|
| Store PostGIS: *password authentication failed* | Cek sandi; uji login di pgAdmin. |
| Store PostGIS: *Connection refused* | PostgreSQL mati atau port salah (5432/5433). |
| Tabel tidak muncul di *New Layer* | Pastikan **schema = `geoportal`**, bukan `public`. |
| Layer Preview kosong | Ulangi *Compute from data* + *Compute from native bounds*, lalu Save. |
| *Validation errors* saat unggah SLD | Nama atribut di `<ogc:PropertyName>` harus sama persis dengan kolom (huruf kecil). |
| Gambar GetMap kosong | WMS 1.3.0 + EPSG:4326 → bbox lintang dulu: `-7.36,112.59,-7.19,112.82`. |
| Port 8080 sudah dipakai | `netstat -ano \| findstr :8080`, tutup aplikasinya, atau ganti port GeoServer. |
