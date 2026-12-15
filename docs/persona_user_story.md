# Persona dan User Story (draf — sesuaikan dengan kelompok)

## Persona

**1. Rina — Staf Perencanaan Angkutan, Dinas Perhubungan Kota Surabaya**
Menyusun usulan rute/halte baru. Butuh peta kecamatan yang belum terlayani,
daftar sekolah/faskes jauh dari halte, dan data yang bisa dibuka di QGIS.

**2. Pak Budi — Kepala Sekolah SMP di Surabaya Utara**
Ingin tahu apakah siswanya bisa memakai Suroboyo Bus: halte terdekat dari sekolah
dan jaraknya. Tidak terbiasa memakai perangkat GIS.

**3. Dimas — Analis data / pengembang aplikasi**
Ingin memakai layer halte dan rute di aplikasinya sendiri lewat layanan standar.

## User story

| # | User story | Kriteria penerimaan | Komponen / fungsi |
|---|---|---|---|
| 1 | Sebagai **staf Dishub**, saya ingin melihat kecamatan dengan persentase sekolah terjangkau paling rendah agar dapat memprioritaskan rute baru. | Peta choropleth & tabel urut tampil < 5 detik; bisa diunduh CSV. | Tab Ringkasan Kecamatan · `fn_ringkasan_kecamatan` |
| 2 | Sebagai **staf Dishub**, saya ingin daftar sekolah dan faskes yang belum terjangkau halte dalam radius tertentu agar bisa menentukan lokasi halte baru. | Radius bisa diubah 100–1000 m; daftar & GeoJSON dapat diunduh. | Tab Keterjangkauan · `fn_akses_fasilitas` (ST_DWithin) |
| 3 | Sebagai **kepala sekolah**, saya ingin mengklik lokasi sekolah saya dan melihat halte terdekat beserta jaraknya. | Klik peta → daftar halte/sekolah/faskes dalam radius + jarak (m). | Tab Radius Layanan · `fn_fasilitas_dalam_radius` |
| 4 | Sebagai **warga**, saya ingin memfilter fasilitas di kecamatan saya agar tahu sekolah dan puskesmas di sekitar. | Pilih kecamatan → jumlah, peta, dan popup (nama, jenis, kecamatan) berubah. | Tab Peta & Filter · ST_Intersects |
| 5 | Sebagai **analis/pengembang**, saya ingin memuat layer halte dan rute ke QGIS atau aplikasi saya tanpa mengunduh berkas. | Layer terbuka via WMS & WFS dengan atribut lengkap; URL tercatat di metadata. | GeoServer WMS/WFS · `dataset_metadata` |
| 6 | Sebagai **pengguna data**, saya ingin mengetahui sumber, tahun, dan lisensi setiap dataset sebelum memakainya. | Halaman katalog menampilkan ≥ 4 dataset lengkap; metadata bisa diunduh. | Tab Katalog Metadata |

## Alur proses bisnis

1. **Produsen** — kontributor OSM, BIG, dan penyedia data rute memperbarui data sumber.
2. **Wali data (kelompok)** — mengunduh ulang data (Overpass/Ina-Geoportal) setiap semester,
   menjalankan validasi (file `03`, `04`), dan memperbarui `dataset_metadata`.
3. **Simpul jaringan (PostGIS + GeoServer + aplikasi)** — data baru dimuat dengan skrip SQL;
   GeoServer membaca tabel yang sama sehingga layanan otomatis ikut terbarui.
4. **Pengguna** — mengakses lewat aplikasi (browser) atau WMS/WFS (QGIS/aplikasi lain).
5. **Umpan balik** — koreksi (misal halte nonaktif/nama salah) dicatat, diverifikasi wali data
   ke GOBIS/Dishub, lalu diperbaiki di OSM dan dimuat ulang.
