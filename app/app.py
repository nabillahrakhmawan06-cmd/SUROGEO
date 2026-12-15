"""Mini Geoportal Fasilitas Publik Surabaya.

Pertanyaan utama: seberapa terjangkau sekolah dan fasilitas kesehatan
dari halte Suroboyo Bus (dan Wira Wiri) di Kota Surabaya?

Semua angka, peta, dan tabel di aplikasi ini berasal dari query
PostGIS (database Geoportal, schema geoportal). Nilai dari pengguna
dikirim sebagai parameter query, tidak disambung ke teks SQL.

Jalankan:  python -m streamlit run app.py
"""
import json

import folium
import pandas as pd
import streamlit as st
from streamlit_folium import st_folium

import db

st.set_page_config(
    page_title="Mini Geoportal Fasilitas Publik Surabaya",
    page_icon="🗺️",
    layout="wide",
)

PUSAT_SBY = [-7.275, 112.735]
WARNA = {
    "Sekolah": "#2b6cb0",
    "Rumah Sakit": "#c53030",
    "Puskesmas": "#dd6b20",
    "Suroboyo Bus": "#0f766e",
    "Wira Wiri": "#7c3aed",
    "Terjangkau": "#2f855a",
    "Belum terjangkau": "#c53030",
}
ATRIBUSI = "© OpenStreetMap contributors · Batas wilayah: BIG"


# ---------------------------------------------------------------
# Koneksi & query (dengan cache 10 menit)
# ---------------------------------------------------------------
@st.cache_resource
def engine():
    return db.buat_engine()


@st.cache_data(ttl=600, show_spinner="Mengambil data dari PostGIS…")
def gdf(sql, params=None):
    return db.query_gdf(engine(), sql, params)


@st.cache_data(ttl=600, show_spinner="Mengambil data dari PostGIS…")
def df(sql, params=None):
    return db.query_df(engine(), sql, params)


def panel_sql(sql, params=None):
    with st.expander("🔎 SQL yang dijalankan di PostGIS"):
        st.code(sql.strip(), language="sql")
        if params:
            st.caption("Parameter: " + ", ".join(f"{k} = {v!r}" for k, v in params.items()))


def tombol_unduh(data, nama_file, key):
    """Unduh hasil query sebagai CSV dan GeoJSON."""
    c1, c2, _ = st.columns([1, 1, 4])
    if "geom" in data.columns:
        tabel = data.drop(columns="geom").copy()
        if not data.empty and (data.geom_type == "Point").all():
            tabel["lon"] = data.geometry.x.round(6)
            tabel["lat"] = data.geometry.y.round(6)
        geojson = data.to_json(na="null", show_bbox=False)
    else:
        tabel, geojson = data, None
    c1.download_button("⬇ CSV", tabel.to_csv(index=False).encode("utf-8-sig"),
                       f"{nama_file}.csv", "text/csv", key=f"csv_{key}")
    if geojson:
        c2.download_button("⬇ GeoJSON", geojson.encode("utf-8"),
                           f"{nama_file}.geojson", "application/geo+json", key=f"gj_{key}")


# ---------------------------------------------------------------
# Helper peta
# ---------------------------------------------------------------
def pusat_zoom(data):
    """Pusat dan level zoom dari batas data (tanpa fit_bounds, supaya peta
    di tab yang belum dibuka tetap ter-zoom benar)."""
    import math
    if data is None or data.empty:
        return PUSAT_SBY, 12
    minx, miny, maxx, maxy = data.total_bounds
    span = max(maxx - minx, maxy - miny, 0.005)
    zoom = int(min(16, max(11, math.floor(math.log2(600 * 360 / (256 * span))))))
    return [(miny + maxy) / 2, (minx + maxx) / 2], zoom


def peta_dasar():
    pusat, zoom = pusat_zoom(batas_terpilih)
    m = folium.Map(location=pusat, zoom_start=zoom, tiles=None, control_scale=True)
    folium.TileLayer("OpenStreetMap", name="OpenStreetMap", attr=ATRIBUSI, opacity=0.7).add_to(m)
    return m


def tambah_batas(m, batas, terpilih=None):
    if batas.empty:
        return
    folium.GeoJson(
        batas,
        name="Batas kecamatan",
        style_function=lambda f: {
            "color": "#1a202c" if f["properties"]["nama"] == terpilih else "#718096",
            "weight": 3 if f["properties"]["nama"] == terpilih else 1,
            "fillOpacity": 0.04 if f["properties"]["nama"] == terpilih else 0,
        },
        tooltip=folium.GeoJsonTooltip(fields=["nama"], aliases=["Kecamatan:"]),
    ).add_to(m)


def tambah_titik(m, data, nama_layer, warna_fn, fields, aliases, radius=5):
    if data.empty:
        return
    folium.GeoJson(
        data,
        name=nama_layer,
        marker=folium.CircleMarker(radius=radius, fill=True, fill_opacity=0.85, weight=1),
        style_function=lambda f: {"fillColor": warna_fn(f["properties"]), "color": "#1a202c"},
        tooltip=folium.GeoJsonTooltip(fields=["nama"], aliases=[""]),
        popup=folium.GeoJsonPopup(fields=fields, aliases=aliases),
    ).add_to(m)


def tambah_rute(m, rute):
    if rute.empty:
        return
    folium.GeoJson(
        rute,
        name="Rute bus",
        style_function=lambda f: {
            "color": WARNA[f["properties"]["moda"]],
            "weight": 3,
            "opacity": 0.6,
            "dashArray": "6 4" if f["properties"]["moda"] == "Wira Wiri" else None,
        },
        tooltip=folium.GeoJsonTooltip(fields=["nama_rute", "moda"], aliases=["Rute:", "Moda:"]),
    ).add_to(m)


def legenda(items):
    html = " &nbsp; ".join(
        f"<span style='display:inline-block;width:11px;height:11px;border-radius:50%;"
        f"background:{w};margin-right:4px'></span>{label}" for label, w in items
    )
    st.markdown(f"<div style='font-size:0.85rem'>{html}</div>", unsafe_allow_html=True)


# ---------------------------------------------------------------
# Header & cek koneksi
# ---------------------------------------------------------------
st.title("🗺️ Mini Geoportal Fasilitas Publik Surabaya")
st.caption(
    "Seberapa terjangkau sekolah dan fasilitas kesehatan dari halte Suroboyo Bus? "
    "· Sumber data: PostgreSQL/PostGIS · " + ATRIBUSI
)

try:
    daftar_kec = df("SELECT nama FROM batas_kecamatan ORDER BY nama")["nama"].tolist()
except Exception as e:  # koneksi gagal: tampilkan petunjuk
    st.error(
        "Tidak bisa terhubung ke database PostGIS.\n\n"
        "Periksa file **app/.env** (PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE), "
        "pastikan layanan PostgreSQL berjalan, dan skrip SQL 01–07 sudah dijalankan.\n\n"
        f"Pesan error: `{e}`"
    )
    st.stop()

# ---------------------------------------------------------------
# Sidebar: filter global
# ---------------------------------------------------------------
with st.sidebar:
    st.header("Filter")
    kec = st.selectbox("Kecamatan", ["Semua"] + daftar_kec)
    moda = st.radio("Moda halte", ["Suroboyo Bus", "Wira Wiri", "Semua"],
                    help="Halte yang dipakai untuk analisis keterjangkauan.")
    radius = st.slider("Radius jalan kaki dari halte (m)", 100, 1000, 500, step=50)
    st.divider()
    st.caption(
        "Filter wilayah memakai ST_Intersects (titik di dalam poligon kecamatan). "
        "Keterjangkauan memakai ST_DWithin pada tipe geography (meter)."
    )

FILTER_KEC = """(CAST(:kec AS text) = 'Semua' OR EXISTS (
        SELECT 1 FROM batas_kecamatan k
        WHERE k.nama = :kec AND ST_Intersects(k.geom, {alias}.geom)))"""

SQL_BATAS = """
SELECT nama, ST_SimplifyPreserveTopology(geom, 0.0001) AS geom
FROM batas_kecamatan"""
batas = gdf(SQL_BATAS)
batas_terpilih = batas[batas["nama"] == kec] if kec != "Semua" else None

tab1, tab2, tab3, tab4, tab5, tab6 = st.tabs([
    "🗺️ Peta & Filter", "🚏 Keterjangkauan Halte", "📍 Radius Layanan",
    "📊 Ringkasan Kecamatan", "📚 Katalog Metadata", "ℹ️ Tentang",
])

# ===============================================================
# TAB 1 — Peta & Filter
# ===============================================================
with tab1:
    pilihan_jenjang = df("SELECT DISTINCT jenjang FROM sekolah ORDER BY 1")["jenjang"].tolist()
    c1, c2, c3 = st.columns([2, 2, 1.2])
    jenjang = c1.multiselect("Jenjang sekolah", pilihan_jenjang, default=pilihan_jenjang)
    jenis = c2.multiselect("Jenis faskes", ["Rumah Sakit", "Puskesmas"],
                           default=["Rumah Sakit", "Puskesmas"])
    with c3:
        tampil_halte = st.checkbox("Tampilkan halte", True)
        tampil_rute = st.checkbox("Tampilkan rute", True)

    sql_fas = f"""
SELECT f.uid, f.kategori, f.nama, f.jenis, f.kecamatan, f.kelurahan, f.geom
FROM v_fasilitas f
WHERE {FILTER_KEC.format(alias='f')}
  AND ((f.kategori = 'Sekolah' AND f.jenis = ANY(CAST(:jenjang AS text[])))
    OR (f.kategori = 'Faskes'  AND f.jenis = ANY(CAST(:jenis AS text[]))))"""
    p_fas = {"kec": kec, "jenjang": jenjang, "jenis": jenis}
    fas = gdf(sql_fas, p_fas)

    sql_halte = f"""
SELECT v.id, v.nama, v.moda, v.rute, v.geom
FROM v_halte_unik v
WHERE {FILTER_KEC.format(alias='v')}
  AND (CAST(:moda AS text) = 'Semua'
       OR (CAST(:moda AS text) = 'Suroboyo Bus' AND v.dilayani_sb)
       OR (CAST(:moda AS text) = 'Wira Wiri'    AND v.dilayani_ww))"""
    p_halte = {"kec": kec, "moda": moda}
    halte = gdf(sql_halte, p_halte)

    sql_rute = f"""
SELECT r.nama_rute, r.moda, ST_SimplifyPreserveTopology(r.geom, 0.00005) AS geom
FROM rute_bus r
WHERE {FILTER_KEC.format(alias='r')}
  AND (CAST(:moda AS text) = 'Semua' OR r.moda = :moda)"""
    rute = gdf(sql_rute, p_halte)

    n_sek = int((fas["kategori"] == "Sekolah").sum())
    n_fk = int((fas["kategori"] == "Faskes").sum())
    m1, m2, m3, m4 = st.columns(4)
    m1.metric("Sekolah", f"{n_sek:,}".replace(",", "."))
    m2.metric("Rumah sakit + puskesmas", n_fk)
    m3.metric(f"Halte ({moda})", len(halte))
    m4.metric("Rute melintas", len(rute))

    m = peta_dasar()
    tambah_batas(m, batas, kec)
    if tampil_rute:
        tambah_rute(m, rute)
    if tampil_halte:
        tambah_titik(m, halte, "Halte",
                     lambda p: WARNA["Suroboyo Bus"] if "Suroboyo" in p["moda"] else WARNA["Wira Wiri"],
                     ["nama", "moda", "rute"], ["Halte", "Moda", "Rute"], radius=4)
    tambah_titik(m, fas, "Sekolah & faskes",
                 lambda p: WARNA["Sekolah"] if p["kategori"] == "Sekolah" else WARNA[p["jenis"]],
                 ["nama", "kategori", "jenis", "kelurahan", "kecamatan"],
                 ["Nama", "Kategori", "Jenis/jenjang", "Kelurahan", "Kecamatan"])
    folium.LayerControl(collapsed=True).add_to(m)
    st_folium(m, height=560, use_container_width=True, returned_objects=[], key="peta1")
    legenda([("Sekolah", WARNA["Sekolah"]), ("Rumah Sakit", WARNA["Rumah Sakit"]),
             ("Puskesmas", WARNA["Puskesmas"]), ("Halte Suroboyo Bus", WARNA["Suroboyo Bus"]),
             ("Halte Wira Wiri", WARNA["Wira Wiri"])])

    st.subheader("Daftar fasilitas")
    st.dataframe(fas.drop(columns="geom"), hide_index=True, width="stretch", height=280)
    tombol_unduh(fas, f"fasilitas_{kec.replace(' ', '_').lower()}", "t1")
    panel_sql(sql_fas, p_fas)

# ===============================================================
# TAB 2 — Keterjangkauan Halte
# ===============================================================
with tab2:
    st.markdown(
        f"Fasilitas dianggap **terjangkau** bila berjarak ≤ **{radius} m** dari halte "
        f"**{moda}** terdekat (kira-kira {round(radius / 80)} menit jalan kaki)."
    )
    sql_akses = """
SELECT uid, kategori, nama, jenis, kecamatan, kelurahan,
       halte_terdekat, rute_halte, jarak_m::float8 AS jarak_m, terjangkau, geom
FROM fn_akses_fasilitas(CAST(:r AS double precision), CAST(:moda AS text))
WHERE CAST(:kec AS text) = 'Semua' OR kecamatan = :kec
ORDER BY jarak_m DESC"""
    p_akses = {"r": radius, "moda": moda, "kec": kec}
    akses = gdf(sql_akses, p_akses)

    def persen(mask):
        sub = akses[mask]
        return (100 * sub["terjangkau"].mean()) if len(sub) else 0.0

    sek = akses["kategori"] == "Sekolah"
    fk = akses["kategori"] == "Faskes"
    k1, k2, k3, k4 = st.columns(4)
    k1.metric(f"Sekolah terjangkau ({int(akses[sek]['terjangkau'].sum())} dari {int(sek.sum())})", f"{persen(sek):.1f}%")
    k2.metric(f"Faskes terjangkau ({int(akses[fk]['terjangkau'].sum())} dari {int(fk.sum())})", f"{persen(fk):.1f}%")
    k3.metric("Median jarak sekolah → halte", f"{akses[sek]['jarak_m'].median():.0f} m" if sek.any() else "-")
    k4.metric("Median jarak faskes → halte", f"{akses[fk]['jarak_m'].median():.0f} m" if fk.any() else "-")

    kiri, kanan = st.columns([3, 2])
    with kiri:
        m2 = peta_dasar()
        tambah_batas(m2, batas, kec)
        halte_akses = gdf(sql_halte, p_halte)
        grup = folium.FeatureGroup(name=f"Radius {radius} m dari halte")
        for _, h in halte_akses.iterrows():
            folium.Circle([h.geom.y, h.geom.x], radius=radius, color=WARNA["Suroboyo Bus"],
                          weight=0, fill=True, fill_opacity=0.08).add_to(grup)
        grup.add_to(m2)
        tambah_titik(m2, halte_akses, "Halte", lambda p: "#1a202c",
                     ["nama", "moda", "rute"], ["Halte", "Moda", "Rute"], radius=3)
        akses_peta = akses.assign(status=akses["terjangkau"].map({True: "Terjangkau", False: "Belum terjangkau"}))
        tambah_titik(m2, akses_peta, "Fasilitas",
                     lambda p: WARNA[p["status"]],
                     ["nama", "kategori", "jenis", "status", "jarak_m", "halte_terdekat", "kecamatan"],
                     ["Nama", "Kategori", "Jenis/jenjang", "Status", "Jarak ke halte (m)", "Halte terdekat", "Kecamatan"])
        folium.LayerControl(collapsed=True).add_to(m2)
        st_folium(m2, height=520, use_container_width=True, returned_objects=[], key="peta2")
        legenda([("Terjangkau", WARNA["Terjangkau"]), ("Belum terjangkau", WARNA["Belum terjangkau"]),
                 ("Halte", "#1a202c")])
    with kanan:
        st.markdown("**Persentase terjangkau per jenis**")
        ringkas = (akses.groupby(["kategori", "jenis"])
                   .agg(jumlah=("uid", "count"), terjangkau=("terjangkau", "sum"),
                        median_jarak_m=("jarak_m", "median"))
                   .reset_index())
        ringkas["persen"] = (100 * ringkas["terjangkau"] / ringkas["jumlah"]).round(1)
        ringkas["median_jarak_m"] = ringkas["median_jarak_m"].round(0)
        ringkas = ringkas.sort_values("persen", ascending=False)
        st.bar_chart(ringkas, x="jenis", y="persen", horizontal=True, sort="-persen",
                     height=40 + 32 * max(len(ringkas), 1), x_label="% terjangkau", y_label="")
        st.dataframe(ringkas, hide_index=True, width="stretch")

    st.subheader("Fasilitas yang belum terjangkau (prioritas)")
    belum = akses[~akses["terjangkau"]]
    st.dataframe(belum.drop(columns=["geom", "uid"]), hide_index=True, width="stretch", height=260)
    tombol_unduh(akses, f"keterjangkauan_{radius}m", "t2")
    panel_sql(sql_akses, p_akses)

# ===============================================================
# TAB 3 — Radius Layanan (klik peta)
# ===============================================================
with tab3:
    st.markdown("Klik sembarang titik di peta (misalnya rumah atau sekolah) untuk melihat "
                "sekolah, faskes, dan halte dalam radius tertentu.")
    r_klik = st.select_slider("Radius dari titik klik (m)", [250, 500, 750, 1000, 1500, 2000], value=1000)
    if "klik" not in st.session_state:
        st.session_state.klik = {"lat": -7.2458, "lng": 112.7378}  # Tugu Pahlawan
    lat, lon = st.session_state.klik["lat"], st.session_state.klik["lng"]

    sql_radius = """
SELECT kategori, nama, jenis, jarak_m::float8 AS jarak_m, geom
FROM fn_fasilitas_dalam_radius(CAST(:lon AS double precision),
                               CAST(:lat AS double precision),
                               CAST(:r AS double precision))"""
    p_radius = {"lon": round(lon, 6), "lat": round(lat, 6), "r": r_klik}
    hasil = gdf(sql_radius, p_radius)

    kiri, kanan = st.columns([3, 2])
    with kiri:
        m3 = folium.Map(location=[lat, lon], zoom_start=15, tiles=None, control_scale=True)
        folium.TileLayer("OpenStreetMap", attr=ATRIBUSI, opacity=0.7).add_to(m3)
        folium.Circle([lat, lon], radius=r_klik, color="#2d3748", weight=2, fill=True,
                      fill_opacity=0.05).add_to(m3)
        folium.CircleMarker([lat, lon], radius=8, color="#ffffff", weight=2, fill=True,
                            fill_color="#1a202c", fill_opacity=1, tooltip="Titik pilihan").add_to(m3)
        tambah_titik(m3, hasil, "Hasil",
                     lambda p: {"Sekolah": WARNA["Sekolah"], "Faskes": WARNA["Rumah Sakit"],
                                "Halte": WARNA["Suroboyo Bus"]}[p["kategori"]],
                     ["nama", "kategori", "jenis", "jarak_m"], ["Nama", "Kategori", "Jenis", "Jarak (m)"])
        klik = st_folium(m3, height=500, use_container_width=True,
                         returned_objects=["last_clicked"], key="peta3")
        legenda([("Sekolah", WARNA["Sekolah"]), ("Faskes", WARNA["Rumah Sakit"]),
                 ("Halte", WARNA["Suroboyo Bus"])])
    if klik and klik.get("last_clicked"):
        baru = klik["last_clicked"]
        if (round(baru["lat"], 6), round(baru["lng"], 6)) != (round(lat, 6), round(lon, 6)):
            st.session_state.klik = baru
            st.rerun()
    with kanan:
        st.caption(f"Titik: {lat:.5f}, {lon:.5f}")
        h1, h2, h3 = st.columns(3)
        h1.metric("Sekolah", int((hasil["kategori"] == "Sekolah").sum()))
        h2.metric("Faskes", int((hasil["kategori"] == "Faskes").sum()))
        h3.metric("Halte", int((hasil["kategori"] == "Halte").sum()))
        st.dataframe(hasil.drop(columns="geom"), hide_index=True, width="stretch", height=380)
    tombol_unduh(hasil, f"radius_{r_klik}m", "t3")
    panel_sql(sql_radius, p_radius)

# ===============================================================
# TAB 4 — Ringkasan Kecamatan (choropleth)
# ===============================================================
with tab4:
    indikator = st.radio("Indikator peta", ["persen_sekolah", "persen_faskes"], horizontal=True,
                         format_func=lambda x: "% sekolah terjangkau" if x == "persen_sekolah" else "% faskes terjangkau")
    sql_ring = """
SELECT kecamatan, jml_halte, jml_sekolah, sekolah_terjangkau,
       persen_sekolah::float8 AS persen_sekolah, jml_faskes, faskes_terjangkau,
       persen_faskes::float8 AS persen_faskes, geom
FROM fn_ringkasan_kecamatan(CAST(:r AS double precision), CAST(:moda AS text))"""
    p_ring = {"r": radius, "moda": moda}
    ring = gdf(sql_ring, p_ring)

    KELAS = [(0, 20, "#f1eef6"), (20, 40, "#bdc9e1"), (40, 60, "#74a9cf"), (60, 80, "#2b8cbe"), (80, 101, "#045a8d")]

    def warna_kelas(v):
        if v is None or pd.isna(v):
            return "#e2e8f0"
        for lo, hi, w in KELAS:
            if lo <= v < hi:
                return w
        return KELAS[-1][2]

    kiri, kanan = st.columns([3, 2])
    with kiri:
        m4 = peta_dasar()
        folium.GeoJson(
            ring,
            name="Keterjangkauan per kecamatan",
            style_function=lambda f: {
                "fillColor": warna_kelas(f["properties"][indikator]),
                "color": "#1a202c" if f["properties"]["kecamatan"] == kec else "#4a5568",
                "weight": 3 if f["properties"]["kecamatan"] == kec else 0.8,
                "fillOpacity": 0.75,
            },
            tooltip=folium.GeoJsonTooltip(
                fields=["kecamatan", "jml_halte", "persen_sekolah", "persen_faskes"],
                aliases=["Kecamatan", f"Halte {moda}", "% sekolah terjangkau", "% faskes terjangkau"]),
        ).add_to(m4)
        folium.LayerControl(collapsed=True).add_to(m4)
        st_folium(m4, height=520, use_container_width=True, returned_objects=[], key="peta4")
        legenda([(f"{lo}–{min(hi, 100)}%", w) for lo, hi, w in KELAS] + [("tanpa fasilitas", "#e2e8f0")])
    with kanan:
        tabel = ring.drop(columns="geom").sort_values(indikator, na_position="first")
        st.dataframe(tabel, hide_index=True, width="stretch", height=520)
    nol = ring[ring["jml_halte"] == 0]["kecamatan"].tolist()
    if nol:
        st.info(f"{len(nol)} kecamatan tidak memiliki halte {moda}: " + ", ".join(nol) + ".")
    tombol_unduh(ring, f"ringkasan_kecamatan_{radius}m", "t4")
    panel_sql(sql_ring, p_ring)

# ===============================================================
# TAB 5 — Katalog Metadata
# ===============================================================
with tab5:
    sql_meta = "SELECT * FROM dataset_metadata ORDER BY dataset_id"
    meta = df(sql_meta)
    st.dataframe(meta[["dataset_id", "judul", "produsen", "tahun_data", "crs_epsg",
                       "tipe_geometri", "jumlah_fitur", "lisensi"]],
                 hide_index=True, width="stretch")
    pilih = st.selectbox("Lihat detail dataset", meta["dataset_id"] + " · " + meta["judul"])
    baris = meta[meta["dataset_id"] == pilih.split(" · ")[0]].iloc[0]

    kiri, kanan = st.columns([3, 2])
    with kiri:
        st.markdown(f"### {baris['judul']}")
        st.markdown(baris["abstrak"])
        st.markdown(
            f"""
| Elemen | Isi |
|---|---|
| Nama tabel (PostGIS) | `geoportal.{baris['nama_tabel']}` |
| Kata kunci | {baris['kata_kunci']} |
| Produsen / sumber | {baris['produsen']} |
| URL sumber | {baris['sumber_url']} |
| Tahun data | {baris['tahun_data']} |
| Sistem koordinat | EPSG:{baris['crs_epsg']} |
| Tipe geometri | {baris['tipe_geometri']} |
| Skala / resolusi | {baris['skala_resolusi']} |
| Jumlah fitur | {baris['jumlah_fitur']} |
| Kualitas / batasan | {baris['kualitas_catatan']} |
| Lisensi | {baris['lisensi']} |
| Atribusi | {baris['atribusi']} |
| Layanan WMS | {baris['layanan_wms'] or '-'} |
| Layanan WFS | {baris['layanan_wfs'] or '-'} |
"""
        )
    with kanan:
        st.markdown("**Unduh**")
        meta_json = json.dumps(baris.to_dict(), ensure_ascii=False, indent=2, default=str)
        st.download_button("⬇ Metadata dataset ini (JSON)", meta_json.encode("utf-8"),
                           f"metadata_{baris['dataset_id']}.json", "application/json")
        st.download_button("⬇ Seluruh katalog (CSV)", meta.to_csv(index=False).encode("utf-8-sig"),
                           "metadata.csv", "text/csv")
        tabel_aman = {  # daftar putih nama tabel -> query
            "batas_kelurahan": "SELECT kode, nama, kecamatan, luas_ha::float8 AS luas_ha, geom FROM batas_kelurahan",
            "batas_kecamatan": "SELECT id, nama, geom FROM batas_kecamatan",
            "sekolah": "SELECT id, osm_id, nama, jenjang, geom FROM sekolah",
            "faskes": "SELECT id, osm_id, nama, jenis, geom FROM faskes",
            "halte": "SELECT id, nama, moda, rute, geom FROM v_halte_unik",
            "rute_bus": "SELECT id, nama_rute, moda, geom FROM rute_bus",
        }
        if st.button("Siapkan unduhan data (GeoJSON)"):
            data_unduh = gdf(tabel_aman[baris["nama_tabel"]])
            st.download_button(f"⬇ {baris['nama_tabel']}.geojson",
                               data_unduh.to_json(na="null").encode("utf-8"),
                               f"{baris['nama_tabel']}.geojson", "application/geo+json")
        st.caption(f"Atribusi wajib: {baris['atribusi']}")
    panel_sql(sql_meta)

# ===============================================================
# TAB 6 — Tentang
# ===============================================================
with tab6:
    st.markdown(
        """
### Tentang geoportal ini
Mini geoportal **Tema A – Fasilitas Publik** untuk tugas besar mata kuliah
Infrastruktur Informasi Geospasial (Teknik Geomatika ITS).

**Pertanyaan utama:** seberapa terjangkau sekolah dan fasilitas kesehatan dari halte
Suroboyo Bus di Kota Surabaya?

**Pengguna sasaran:** Dinas Perhubungan dan Bappeda (perencanaan rute/halte baru),
Dinas Pendidikan dan Dinas Kesehatan, serta warga yang mencari akses transportasi umum.

### Arsitektur
`Sumber data terbuka (OSM, BIG)` → `QGIS/SQL (validasi)` → `PostgreSQL + PostGIS`
→ **(1)** aplikasi ini (Streamlit + Folium) dan **(2)** GeoServer (WMS/WFS) untuk QGIS/aplikasi lain.

### Metode singkat
- Halte aktif = halte OSM yang berjarak ≤ 20 m dari jalur rute.
- Jarak fasilitas → halte terdekat dihitung dengan operator KNN (`<->`) lalu
  `ST_Distance` pada tipe *geography* (meter).
- Filter wilayah memakai `ST_Intersects` antara titik dan poligon kecamatan.

### Keterbatasan
- Data OSM tidak dijamin lengkap; sekolah dan faskes diwakili titik.
- Jarak dihitung garis lurus, bukan jarak jalan kaki sebenarnya di jaringan jalan.
- Rute dan halte perlu dicocokkan dengan data operasional terbaru (Dishub/GOBIS).

### Atribusi
© OpenStreetMap contributors (ODbL) · Batas wilayah: Badan Informasi Geospasial ·
Rute: repositori Transum-Surabaya · Basemap: © OpenStreetMap
"""
    )
