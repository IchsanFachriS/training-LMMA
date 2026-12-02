from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles

from db import get_conn

BASE_DIR = Path(__file__).resolve().parent
FRONTEND_DIR = BASE_DIR.parent / "frontend"

app = FastAPI(title="WebGIS LMMA Indonesia")


@app.get("/api/lokasi")
def ambil_semua_lokasi(jenis: str | None = None):
    """GET /api/lokasi -> FeatureCollection dari tabel lokasi
    GET /api/lokasi?jenis=gudang -> hanya jenis tersebut
    """
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature',
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis)
      ) ORDER BY id), '[]'::json)) AS fc FROM lokasi"""
    params = []
    if jenis:
        sql += " WHERE jenis = %s"
        params.append(jenis)
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]


@app.get("/api/lokasi/{lokasi_id}")
def ambil_satu_lokasi(lokasi_id: int):
    """GET /api/lokasi/1 -> satu Feature, atau 404 jika tidak ada"""
    sql = """SELECT json_build_object(
      'type', 'Feature',
      'geometry', ST_AsGeoJSON(geom)::json,
      'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis)
    ) AS f FROM lokasi WHERE id = %s"""
    with get_conn() as conn:
        row = conn.execute(sql, (lokasi_id,)).fetchone()
    if row is None:
        raise HTTPException(404, "Lokasi tidak ditemukan")
    return row["f"]

# No. 6 Menampilkan Outlet dalam GeoJSON
@app.get("/api/outlet.geojson")
def outlet_geojson():
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature', 'geometry', geometry,
        'properties', json_build_object(
          'id', id, 'nama', nama, 'kategori', kategori,
          'omzet_jt', omzet_jt, 'area', area)
      )), '[]'::json)) AS fc FROM v_outlet_geojson"""
    with get_conn() as conn:
        return conn.execute(sql).fetchone()["fc"]

# No. 1 dan 3 Menampilkan Seluruh Outlet dan Filter dengan Kategori
@app.get("/api/outlet")
def ambil_semua_outlet(kategori: str | None = None):
    sql = """SELECT json_build_object(
    'type', 'FeatureCollection',
    'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature', 
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object(
          'id', id, 'nama', nama, 'kategori', kategori)
      ) ORDER BY id), '[]'::json)) AS fc FROM outlet_bandung"""
    params = []
    if kategori:
        sql += " WHERE kategori = %s"
        params.append(kategori)
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]

# No. 2 Menampilkan Satu Outlet Berdasarkan ID
@app.get("/api/outlet/{outlet_id}")
def ambil_satu_outlet(outlet_id: int):
    sql = """SELECT json_build_object(
      'type', 'Feature',
      'geometry', ST_AsGeoJSON(geom)::json,
      'properties', json_build_object('id', id, 'nama', nama, 'kategori', kategori)
      ) AS f FROM outlet_bandung WHERE id = %s"""
    with get_conn() as conn:
        row = conn.execute(sql, (outlet_id,)).fetchone()
    if row is None:
        raise HTTPException(404, "Outlet tidak ditemukan")
    return row["f"]

# No. 4 Menampilkan Seluruh Pelanggan
@app.get("/api/pelanggan")
def semua_pelanggan():
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature',
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object('id', id, 'nama', nama, 'kategori', kategori)
        ) ORDER BY id), '[]'::json)) AS fc FROM pelanggan"""
        
    with get_conn() as conn:
        return conn.execute(sql).fetchone()["fc"]

# No. 5 Menampilkan Area Layanan
@app.get("/api/area-layanan")
def semua_area_layanan():
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features',COALESCE(json_agg(json_build_object(
        'type', 'Feature',
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object('id', id, 'kode', kode, 'nama', nama)
        ) ORDER BY id), '[]'::json)) AS FC FROM area_layanan"""

    with get_conn() as conn:
        return conn.execute(sql).fetchone()["fc"]
        
app.mount("/", StaticFiles(directory=FRONTEND_DIR, html=True), name="frontend")
