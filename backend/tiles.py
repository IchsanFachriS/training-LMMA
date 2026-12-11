"""Minggu 6 Sesi 2: raster tile outlet.

Server menggambar titik outlet menjadi gambar PNG 256x256 per tile (z/x/y), seperti basemap.
Browser hanya menerima gambar, bukan koordinat. Cara kerja dan batasnya dibahas di README.
"""
import math
from io import BytesIO

from fastapi import APIRouter, HTTPException, Path, Response
from PIL import Image, ImageDraw

from db import get_conn

router = APIRouter()

UKURAN = 256            # piksel per sisi tile
SKALA = 2               # digambar 2x lebih besar, lalu dikecilkan agar tepi lingkaran halus
WARNA = {"retail": (32, 107, 170, 235), "kafe": (224, 155, 26, 235)}   # sama dengan peta.js
WARNA_LAIN = (136, 136, 136, 235)
TEPI = (255, 255, 255, 255)
RADIUS_MAKS = 12        # piksel; titik di luar tile tetap digambar bila separuhnya masuk


def radius_titik(omzet_jt: int | None) -> float:
    """Sama dengan ukuranOmzet() di peta.js."""
    return 4 + (omzet_jt or 0) / 15


def batas_tile(z: int, x: int, y: int) -> tuple[float, float, float, float]:
    """Kotak tile dalam derajat: (barat, selatan, timur, utara)."""
    n = 2 ** z
    barat = x / n * 360 - 180
    timur = (x + 1) / n * 360 - 180
    utara = math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * y / n))))
    selatan = math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * (y + 1) / n))))
    return barat, selatan, timur, utara


def ke_piksel(lng: float, lat: float, z: int, x: int, y: int) -> tuple[float, float]:
    """Koordinat (lng, lat) -> posisi piksel di dalam tile (0..256), proyeksi Web Mercator."""
    n = 2 ** z
    px = ((lng + 180) / 360 * n - x) * UKURAN
    py = ((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n - y) * UKURAN
    return px, py


def gambar_tile(z: int, x: int, y: int, baris: list[dict]) -> bytes:
    """Gambar semua titik di `baris` (kunci: kategori, omzet_jt, lng, lat) menjadi PNG transparan."""
    besar = UKURAN * SKALA
    img = Image.new("RGBA", (besar, besar), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for b in baris:
        px, py = ke_piksel(b["lng"], b["lat"], z, x, y)
        r = radius_titik(b["omzet_jt"])
        cx, cy, rr = px * SKALA, py * SKALA, r * SKALA
        draw.ellipse(
            (cx - rr, cy - rr, cx + rr, cy + rr),
            fill=WARNA.get(b["kategori"], WARNA_LAIN),
            outline=TEPI,
            width=int(1.5 * SKALA),
        )
    img = img.resize((UKURAN, UKURAN), Image.LANCZOS)
    buf = BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


@router.get("/tiles/outlet/{z}/{x}/{y}.png")
def tile_outlet(
    z: int = Path(ge=0, le=19),
    x: int = Path(ge=0),
    y: int = Path(ge=0),
):
    """GET /tiles/outlet/13/6544/4250.png -> gambar PNG 256x256 berisi titik outlet di tile itu.
    Tile tanpa outlet tetap 200 (PNG transparan), karena Leaflet meminta semua tile yang terlihat.
    """
    if x >= 2 ** z or y >= 2 ** z:
        raise HTTPException(404, "Tile di luar jangkauan")

    barat, selatan, timur, utara = batas_tile(z, x, y)
    # Lebarkan kotak sebesar radius titik terbesar, supaya titik di tepi tile tidak terpotong
    pad_lng = (timur - barat) * RADIUS_MAKS / UKURAN
    pad_lat = (utara - selatan) * RADIUS_MAKS / UKURAN

    sql = """SELECT kategori, omzet_jt, ST_X(geom) AS lng, ST_Y(geom) AS lat
             FROM outlet_bandung
             WHERE geom && ST_MakeEnvelope(%s, %s, %s, %s, 4326)"""
    params = (barat - pad_lng, selatan - pad_lat, timur + pad_lng, utara + pad_lat)
    with get_conn() as conn:
        baris = conn.execute(sql, params).fetchall()

    return Response(
        content=gambar_tile(z, x, y, baris),
        media_type="image/png",
        headers={"Cache-Control": "public, max-age=60"},
    )
