"""Koneksi ke PostGIS dan helper query.

Kredensial dibaca dari variabel lingkungan (file .env di folder app/),
bukan ditulis di kode. Lihat .env.example.
"""
from decimal import Decimal
from pathlib import Path
import os

import geopandas as gpd
import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

load_dotenv(Path(__file__).resolve().parent / ".env")


def buat_engine():
    url = URL.create(
        "postgresql+psycopg",
        username=os.getenv("PGUSER", "postgres"),
        password=os.getenv("PGPASSWORD", ""),
        host=os.getenv("PGHOST", "localhost"),
        port=int(os.getenv("PGPORT", "5432")),
        database=os.getenv("PGDATABASE", "Geoportal"),
    )
    return create_engine(
        url,
        pool_pre_ping=True,
        connect_args={"options": "-c search_path=geoportal,public"},
    )


def _bersihkan(df):
    """Ubah Decimal (tipe numeric PostgreSQL) menjadi float agar bisa
    dijadikan JSON/GeoJSON."""
    for kolom in df.columns:
        if df[kolom].dtype == object:
            df[kolom] = df[kolom].map(lambda v: float(v) if isinstance(v, Decimal) else v)
    return df


def query_gdf(engine, sql, params=None):
    """Jalankan query yang mengembalikan kolom geometri bernama geom."""
    with engine.connect() as con:
        gdf = gpd.read_postgis(text(sql), con, geom_col="geom", params=params or {}, crs=4326)
    return _bersihkan(gdf)


def query_df(engine, sql, params=None):
    """Jalankan query tabular (tanpa geometri)."""
    with engine.connect() as con:
        df = pd.read_sql(text(sql), con, params=params or {})
    return _bersihkan(df)
