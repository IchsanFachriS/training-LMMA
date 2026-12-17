from pathlib import Path
from typing import Literal

import psycopg
from fastapi import FastAPI, HTTPException, Query
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from db import get_conn
from tiles import router as tiles_router

BASE_DIR = Path(__file__).resolve().parent
FRONTEND_DIR = BASE_DIR.parent / "frontend"

app = FastAPI(title="WebGIS LMMA Indonesia")
app.include_router(tiles_router)   # Minggu 6 Sesi 2: /tiles/outlet/{z}/{x}/{y}.png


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


@app.get("/api/lokasi/terdekat")
def lokasi_dalam_radius(
    lng: float = Query(ge=-180, le=180),
    lat: float = Query(ge=-90, le=90),
    radius_m: int = Query(gt=0, le=50000),
    jenis: str | None = None,
):
    """GET /api/lokasi/terdekat?lng=107.61&lat=-6.91&radius_m=2000
    -> FeatureCollection lokasi dalam radius (meter), diurutkan dari yang terdekat.
    Setiap fitur punya properties.jarak_m. Opsional: &jenis=gudang

    PENTING: fungsi ini harus ditulis SEBELUM /api/lokasi/{lokasi_id}.
    Kalau sesudahnya, kata "terdekat" dianggap {lokasi_id} dan hasilnya 422.
    """
    sql = """WITH titik AS (
      SELECT ST_SetSRID(ST_MakePoint(%s, %s), 4326)::geography AS g
    ), hasil AS (
      SELECT l.id, l.nama, l.jenis, l.kapasitas, l.geom,
             ROUND(ST_Distance(l.geom::geography, t.g)) AS jarak_m
      FROM lokasi l, titik t
      WHERE ST_DWithin(l.geom::geography, t.g, %s)"""
    params = [lng, lat, radius_m]
    if jenis:
        sql += " AND l.jenis = %s"
        params.append(jenis)
    sql += """
    )
    SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature',
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis,
                                        'kapasitas', kapasitas, 'jarak_m', jarak_m)
      ) ORDER BY jarak_m, id), '[]'::json)) AS fc FROM hasil"""
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]


## B. GET | `/api/lokasi/knn?lng=&lat=&n=
@app.get("/api/lokasi/knn")
def lokasi_terdekat(
    lng: float = Query(ge=-180, le=180),
    lat: float = Query(ge=-90, le=90),
    n: int = Query(default=3, ge=1, le=10),
    jenis: str | None = None,
):
    sql = """WITH titik AS (
      SELECT ST_SetSRID(ST_MakePoint(%s, %s), 4326) AS g),
        hasil AS (
        SELECT l.id, l.nama, l.jenis, l.geom,
        ROUND(ST_Distance(l.geom::geography, t.g::geography)) AS jarak_m,
        row_number() OVER (ORDER BY l.geom <-> t.g) AS urutan
      FROM lokasi l, titik t"""
    params = [lng, lat]
    sql += """
      ORDER BY l.geom <-> t.g
      LIMIT %s
    )
    SELECT json_build_object(
    'type', 'FeatureCollection',
    'features', COALESCE(json_agg(json_build_object(
      'type', 'Feature',
      'geometry', ST_AsGeoJSON(geom)::json,
      'properties', json_build_object('id', id, 'nama', nama, 'jenis', jenis,
      'urutan', urutan, 'jarak_m', jarak_m)
    ) ORDER BY urutan), '[]'::json)) AS fc FROM hasil"""
    params.append(n)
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


@app.get("/api/outlet/terdekat")
def outlet_terdekat(
    lng: float = Query(ge=-180, le=180),
    lat: float = Query(ge=-90, le=90),
    n: int = Query(default=3, ge=1, le=10),
    kategori: Literal["retail", "kafe"] | None = None,
):
    """Minggu 6 Sesi 2: n outlet terdekat dari satu titik (KNN), berapa pun jaraknya.
    GET /api/outlet/terdekat?lng=107.6098&lat=-6.9147&n=3
    properties tambahan: urutan (1 = paling dekat) dan jarak_m.
    <-> hanya untuk mengurutkan (derajat, pakai index GiST); jarak meter dari ST_Distance geography.
    Ditulis SEBELUM route /api/outlet/{id} (jika ada), supaya "terdekat" tidak dibaca sebagai id.
    """
    sql = """WITH titik AS (
      SELECT ST_SetSRID(ST_MakePoint(%s, %s), 4326) AS g
    ), hasil AS (
      SELECT o.id, o.nama, o.kategori, o.omzet_jt, o.geom,
             ROUND(ST_Distance(o.geom::geography, t.g::geography)) AS jarak_m,
             row_number() OVER (ORDER BY o.geom <-> t.g) AS urutan
      FROM outlet_bandung o, titik t"""
    params = [lng, lat]
    if kategori:
        sql += " WHERE o.kategori = %s"
        params.append(kategori)
    sql += """
      ORDER BY o.geom <-> t.g
      LIMIT %s
    )
    SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature',
        'geometry', ST_AsGeoJSON(geom)::json,
        'properties', json_build_object('id', id, 'nama', nama, 'kategori', kategori,
                                        'omzet_jt', omzet_jt, 'urutan', urutan, 'jarak_m', jarak_m)
      ) ORDER BY urutan), '[]'::json)) AS fc FROM hasil"""
    params.append(n)
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]


def parse_bbox(bbox: str) -> list[float]:
    """'xmin,ymin,xmax,ymax' -> [xmin, ymin, xmax, ymax], atau 422 jika formatnya salah."""
    try:
        angka = [float(x) for x in bbox.split(",")]
    except ValueError:
        angka = []
    if len(angka) != 4 or angka[0] >= angka[2] or angka[1] >= angka[3]:
        raise HTTPException(422, "bbox harus 4 angka: xmin,ymin,xmax,ymax (bujur dulu, min < max)")
    return angka


@app.get("/api/outlet.geojson")
def outlet_geojson(
    kategori: Literal["retail", "kafe"] | None = None,
    bbox: str | None = Query(default=None, description="xmin,ymin,xmax,ymax"),
):
    """Outlet + nama area layanan.
    Minggu 6 Sesi 2: filter opsional
      ?kategori=kafe                       -> hanya kategori itu
      ?bbox=107.58,-6.95,107.64,-6.88      -> hanya yang ada di kotak layar peta
    Keduanya boleh digabung.
    """
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature', 'geometry', ST_AsGeoJSON(o.geom)::json,
        'properties', json_build_object(
          'id', o.id, 'nama', o.nama, 'kategori', o.kategori,
          'omzet_jt', o.omzet_jt, 'area', a.nama)
      ) ORDER BY o.id), '[]'::json)) AS fc
    FROM outlet_bandung o
    LEFT JOIN area_layanan a ON ST_Within(o.geom, a.geom)"""
    where, params = [], []
    if kategori:
        where.append("o.kategori = %s")
        params.append(kategori)
    if bbox:
        where.append("o.geom && ST_MakeEnvelope(%s, %s, %s, %s, 4326)")
        params.extend(parse_bbox(bbox))
    if where:
        sql += " WHERE " + " AND ".join(where)
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]


@app.get("/api/outlet-umum.geojson")
def outlet_umum_geojson(kategori: Literal["retail", "kafe"] | None = None):
    """Minggu 6 Sesi 2: versi /api/outlet.geojson dengan koordinat DIGENERALISASI.
    Membaca VIEW v_outlet_umum (titik di-snap ke grid ~110 m), bukan tabel outlet_bandung.
    Bentuk response sama dengan /api/outlet.geojson, jadi frontend cukup mengganti URL.
    Butuh sql/06b_view_outlet_generalisasi.sql.
    """
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature', 'geometry', geometry,
        'properties', json_build_object(
          'id', id, 'nama', nama, 'kategori', kategori,
          'omzet_jt', omzet_jt, 'area', area)
      ) ORDER BY id), '[]'::json)) AS fc FROM v_outlet_umum"""
    params = []
    if kategori:
        sql += " WHERE kategori = %s"
        params.append(kategori)
    with get_conn() as conn:
        return conn.execute(sql, params).fetchone()["fc"]


@app.get("/api/area-layanan.geojson")
def area_layanan_geojson():
    """Minggu 6: polygon area layanan + ringkasan untuk peta tematik (choropleth).
    properties: id, kode, nama, target, jumlah_outlet, total_omzet_jt, capaian_pct
    Butuh VIEW v_area_ringkasan (sql/06_view_area_ringkasan.sql).
    """
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
        'type', 'Feature', 'geometry', geometry,
        'properties', json_build_object(
          'id', id, 'kode', kode, 'nama', nama, 'target', target,
          'jumlah_outlet', jumlah_outlet, 'total_omzet_jt', total_omzet_jt,
          'capaian_pct', capaian_pct)
      ) ORDER BY id), '[]'::json)) AS fc FROM v_area_ringkasan"""
    with get_conn() as conn:
        return conn.execute(sql).fetchone()["fc"]

# No. 2 Dua Endpoint baru
## A. GET | `/api/area-layanan/kinerja.geojson`
@app.get("/api/area-layanan/kinerja.geojson")
def area_layanan_kinerja():
    sql = """SELECT json_build_object(
      'type', 'FeatureCollection',
      'features', COALESCE(json_agg(json_build_object(
      'type', 'Feature', 'geometry', geometry,
      'properties', json_build_object(
        'id', id, 'area', area, 'luas_km2', luas_km2, 'jumlah_outlet', jumlah_outlet,
        'rata_omzet_jt', rata_omzet_jt, 'label_point', label_point)
      ) ORDER BY id), '[]'::json)) AS fc from v_area_kinerja"""
    with get_conn() as conn:
        return conn.execute(sql).fetchone()["fc"]


app.mount("/", StaticFiles(directory=FRONTEND_DIR, html=True), name="frontend")
