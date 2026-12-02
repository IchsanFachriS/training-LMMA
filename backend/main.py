from pathlib import Path

from typing import Literal

import psycopg
from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from db import get_conn

BASE_DIR = Path(__file__).resolve().parent
FRONTEND_DIR = BASE_DIR.parent / "frontend"

app = FastAPI(title="WebGIS LMMA Indonesia")


class LokasiIn(BaseModel):
    """Bentuk body JSON untuk POST /api/lokasi. Pydantic memeriksanya otomatis (422 jika salah)."""
    nama: str = Field(min_length=1, max_length=100)
    jenis: Literal["kantor", "gudang", "outlet"]
    kapasitas: int = Field(default=0, ge=0)
    lng: float = Field(ge=-180, le=180)
    lat: float = Field(ge=-90, le=90)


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
        'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis, 'kapasitas', kapasitas)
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
      'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis, 'kapasitas', kapasitas)
    ) AS f FROM lokasi WHERE id = %s"""
    with get_conn() as conn:
        row = conn.execute(sql, (lokasi_id,)).fetchone()
    if row is None:
        raise HTTPException(404, "Lokasi tidak ditemukan")
    return row["f"]


@app.post("/api/lokasi", status_code=201)
def tambah_lokasi(data: LokasiIn):
    """POST /api/lokasi -> 201 + Feature baru (disimpan permanen di database)
    Body: {"nama": "...", "jenis": "gudang", "kapasitas": 100, "lng": 107.63, "lat": -6.91}
    """
    sql = """INSERT INTO lokasi (nama, jenis, kapasitas, geom)
             VALUES (%s, %s, %s, ST_SetSRID(ST_MakePoint(%s, %s), 4326))
             RETURNING id"""
    params = (data.nama, data.jenis, data.kapasitas, data.lng, data.lat)
    with get_conn() as conn:          # keluar dari blok 'with' tanpa error = COMMIT
        lokasi_id = conn.execute(sql, params).fetchone()["id"]
    return ambil_satu_lokasi(lokasi_id)


@app.put("/api/lokasi/{lokasi_id}")
def ubah_lokasi(lokasi_id: int, data: LokasiIn):
    """PUT /api/lokasi/1 -> 200 + Feature setelah diubah, atau 404 jika id tidak ada
    PUT mengganti SEMUA field, jadi body harus lengkap seperti POST.
    """
    sql = """UPDATE lokasi
             SET nama = %s, jenis = %s, kapasitas = %s,
                 geom = ST_SetSRID(ST_MakePoint(%s, %s), 4326)
             WHERE id = %s
             RETURNING id"""
    params = (data.nama, data.jenis, data.kapasitas, data.lng, data.lat, lokasi_id)
    with get_conn() as conn:
        row = conn.execute(sql, params).fetchone()
    if row is None:
        raise HTTPException(404, "Lokasi tidak ditemukan")
    return ambil_satu_lokasi(lokasi_id)


@app.delete("/api/lokasi/{lokasi_id}", status_code=204)
def hapus_lokasi(lokasi_id: int):
    """DELETE /api/lokasi/1 -> 204 (tanpa body), 404 jika id tidak ada,
    409 jika lokasi masih dipakai tabel lain (foreign key).
    """
    try:
        with get_conn() as conn:
            row = conn.execute(
                "DELETE FROM lokasi WHERE id = %s RETURNING id", (lokasi_id,)
            ).fetchone()
    except psycopg.errors.ForeignKeyViolation:
        raise HTTPException(409, "Lokasi masih dipakai data lain, hapus data terkait dulu")
    if row is None:
        raise HTTPException(404, "Lokasi tidak ditemukan")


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


app.mount("/", StaticFiles(directory=FRONTEND_DIR, html=True), name="frontend")
