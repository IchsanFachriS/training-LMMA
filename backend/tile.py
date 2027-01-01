# tile.py: Minggu 9 Sesi 1, peta dikirim per kotak kecil (tile), bukan sekaligus
import io

from fastapi import APIRouter, HTTPException, Response
from PIL import Image, ImageDraw

from db import get_conn

router = APIRouter(tags=["tile"])

UKURAN = 256                  # satu tile = gambar 256 x 256 piksel
ZOOM_MAKS_RASTER = 16         # dibatasi: makin besar zoom, makin mudah menebak posisi asli dari gambar
ZOOM_MAKS_VEKTOR = 16
WARNA = {"retail": "#206baa", "kafe": "#e09b1a", "gudang": "#2e9e5b"}
CACHE = {"Cache-Control": "public, max-age=3600"}   # browser boleh menyimpan tile 1 jam


def periksa_alamat(z: int, x: int, y: int, zoom_maks: int):
    """Di zoom z hanya ada 2^z kolom dan 2^z baris tile. Di luar itu: 404."""
    if not (0 <= z <= zoom_maks) or not (0 <= x < 2**z) or not (0 <= y < 2**z):
        raise HTTPException(404, "Tile tidak ada")


@router.get("/api/titik-ramai.geojson")
def titik_ramai_geojson():
    """Pembanding: 50.000 titik dikirim sekaligus sebagai GeoJSON."""
    with get_conn() as conn:
        return conn.execute(
            """SELECT json_build_object(
                 'type', 'FeatureCollection',
                 'features', COALESCE(json_agg(json_build_object(
                   'type', 'Feature',
                   'geometry', ST_AsGeoJSON(geom)::json,
                   'properties', json_build_object('id', id, 'nama', nama, 'kategori', kategori, 'nilai', nilai)
                 )), '[]'::json)) AS fc FROM titik_ramai"""
        ).fetchone()["fc"]


@router.get("/tile/raster/{z}/{x}/{y}.png")
def tile_raster(z: int, x: int, y: int):
    """Raster tile: server menggambar titik menjadi PNG. Browser hanya menerima gambar."""
    periksa_alamat(z, x, y, ZOOM_MAKS_RASTER)
    with get_conn() as conn:
        titik = conn.execute(
            """SELECT DISTINCT kategori, ST_X(p) AS px, ST_Y(p) AS py
               FROM (
                 SELECT kategori,
                        ST_AsMVTGeom(ST_Transform(geom, 3857), ST_TileEnvelope(%(z)s, %(x)s, %(y)s), 256, 8) AS p
                 FROM titik_ramai
                 WHERE geom && ST_Transform(ST_TileEnvelope(%(z)s, %(x)s, %(y)s, margin => 0.03), 4326)
               ) AS t
               WHERE p IS NOT NULL
               ORDER BY py, px""",
            {"z": z, "x": x, "y": y},
        ).fetchall()

    gambar = Image.new("RGBA", (UKURAN, UKURAN), (0, 0, 0, 0))   # kanvas transparan
    pena = ImageDraw.Draw(gambar)
    for t in titik:
        px, py = t["px"], t["py"]
        pena.ellipse([px - 3, py - 3, px + 3, py + 3], fill=WARNA[t["kategori"]], outline="white")

    berkas = io.BytesIO()
    gambar.save(berkas, "PNG")
    return Response(berkas.getvalue(), media_type="image/png", headers=CACHE)


@router.get("/tile/vektor/{z}/{x}/{y}.mvt")
def tile_vektor(z: int, x: int, y: int):
    """Vector tile: PostGIS memotong data per kotak. Browser yang menggambar, jadi titik bisa diklik.
    Zoom jauh (di bawah 12): cukup kirim 1 dari 10 titik, karena di layar titiknya bertumpuk.
    """
    periksa_alamat(z, x, y, ZOOM_MAKS_VEKTOR)
    with get_conn() as conn:
        isi = conn.execute(
            """WITH isi AS (
                 SELECT id, nama, kategori, nilai,
                        ST_AsMVTGeom(ST_Transform(geom, 3857), ST_TileEnvelope(%(z)s, %(x)s, %(y)s)) AS geom
                 FROM titik_ramai
                 WHERE geom && ST_Transform(ST_TileEnvelope(%(z)s, %(x)s, %(y)s), 4326)
                   AND (%(z)s >= 12 OR id %% 10 = 0)
               )
               SELECT ST_AsMVT(isi, 'titik') AS tile FROM isi""",
            {"z": z, "x": x, "y": y},
        ).fetchone()["tile"]
    return Response(bytes(isi), media_type="application/vnd.mapbox-vector-tile", headers=CACHE)
