"""Uji kinerja SUROGEO untuk Tabel 5.1.
Jalankan dari folder app (venv aktif), saat Streamlit dan GeoServer menyala:
    python uji_kinerja.py
Setiap skenario diulang 5 kali; dilaporkan median dan waktu terlama (detik).
Batas acuan INSPIRE untuk layanan view: 5 detik.
"""
import statistics
import time
import urllib.request

import folium

import db

ULANG = 5
STREAMLIT = "http://localhost:8501"
GEOSERVER = "http://localhost:8080/geoserver/geoportal_sby"
BBOX = "112.59,-7.36,112.85,-7.18"  # Kota Surabaya (lon/lat)

engine = db.buat_engine()


def http_get(url):
    with urllib.request.urlopen(url, timeout=60) as r:
        data = r.read()
        if r.status != 200:
            raise RuntimeError(f"HTTP {r.status}")
        return data


def akses_aplikasi():
    http_get(STREAMLIT)
    http_get(STREAMLIT + "/_stcore/health")


def peta_interaktif():
    kec = db.query_gdf(engine, "SELECT id, nama, geom FROM batas_kecamatan")
    fas = db.query_gdf(engine, "SELECT * FROM v_fasilitas")
    hal = db.query_gdf(engine, "SELECT id, nama, moda, rute, geom FROM v_halte_unik")
    rute = db.query_gdf(engine, "SELECT id, nama_rute, moda, geom FROM rute_bus")
    m = folium.Map(location=[-7.27, 112.74], zoom_start=12)
    for g in (kec, rute, fas, hal):
        folium.GeoJson(g.to_json()).add_to(m)
    m.get_root().render()


def filter_data():
    db.query_gdf(engine,
                 "SELECT * FROM v_fasilitas WHERE kecamatan = :k",
                 {"k": "Gubeng"})


def analisis_spasial():
    db.query_gdf(engine,
                 "SELECT * FROM fn_akses_fasilitas(CAST(:r AS double precision), CAST(:m AS text))",
                 {"r": 500, "m": "Suroboyo Bus"})
    db.query_gdf(engine,
                 "SELECT * FROM fn_fasilitas_dalam_radius(CAST(:x AS double precision), "
                 "CAST(:y AS double precision), CAST(:r AS double precision))",
                 {"x": 112.7378, "y": -7.2458, "r": 1000})


def unduh_data():
    g = db.query_gdf(engine, "SELECT id, osm_id, nama, jenjang, geom FROM sekolah")
    g.to_json()
    g.drop(columns="geom").to_csv(index=False)


def layanan_ogc():
    http_get(f"{GEOSERVER}/wms?service=WMS&version=1.1.1&request=GetMap"
             f"&layers=geoportal_sby:batas_kecamatan&styles=&bbox={BBOX}"
             "&width=768&height=768&srs=EPSG:4326&format=image/png")
    http_get(f"{GEOSERVER}/ows?service=WFS&version=2.0.0&request=GetFeature"
             "&typeNames=geoportal_sby:sekolah&outputFormat=application/json")


SKENARIO = [
    ("Akses aplikasi", akses_aplikasi),
    ("Peta interaktif", peta_interaktif),
    ("Filter data", filter_data),
    ("Analisis spasial", analisis_spasial),
    ("Unduh data", unduh_data),
    ("Layanan WMS/WFS", layanan_ogc),
]

print(f"{'Aspek':<18}{'Median (s)':>12}{'Terlama (s)':>13}  Status")
for nama, fungsi in SKENARIO:
    waktu = []
    try:
        fungsi()  # pemanasan, tidak dihitung
        for _ in range(ULANG):
            t0 = time.perf_counter()
            fungsi()
            waktu.append(time.perf_counter() - t0)
        med, maks = statistics.median(waktu), max(waktu)
        status = "Berhasil" if maks <= 5 else "Lebih dari 5 detik"
        print(f"{nama:<18}{med:>12.2f}{maks:>13.2f}  {status}")
    except Exception as e:
        print(f"{nama:<18}{'-':>12}{'-':>13}  Gagal: {e}")
        