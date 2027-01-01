# layer.py: Minggu 7, upload data spasial (GeoJSON atau Shapefile .zip) menjadi layer di PostGIS
import io
import json
import tempfile
import zipfile
from pathlib import Path, PurePosixPath

import geopandas as gpd
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from psycopg.types.json import Jsonb

from db import get_conn
from kunci import wajib_kunci

router = APIRouter(prefix="/api/layer", tags=["layer"])

MAKS_UKURAN_MB = 10           # ukuran file upload
MAKS_ISI_ZIP_MB = 50          # ukuran isi zip setelah diekstrak (cegah zip bomb)
MAKS_FITUR = 5000             # jumlah fitur per layer
EKSTENSI_BOLEH = {".geojson", ".json", ".zip"}


async def baca_dengan_batas(file: UploadFile) -> bytes:
    """Baca file per 1 MB dan berhenti begitu melewati batas ukuran (413)."""
    batas = MAKS_UKURAN_MB * 1024 * 1024
    isi = bytearray()
    while potongan := await file.read(1024 * 1024):
        isi += potongan
        if len(isi) > batas:
            raise HTTPException(413, f"File terlalu besar, maksimal {MAKS_UKURAN_MB} MB")
    return bytes(isi)


def baca_geojson(isi: bytes) -> gpd.GeoDataFrame:
    try:
        return gpd.read_file(io.BytesIO(isi))
    except Exception:
        raise HTTPException(422, "Isi file tidak bisa dibaca sebagai GeoJSON")


def baca_shapefile_zip(isi: bytes) -> gpd.GeoDataFrame:
    """Ekstrak zip ke folder sementara lalu baca file .shp di dalamnya."""
    try:
        arsip = zipfile.ZipFile(io.BytesIO(isi))
    except zipfile.BadZipFile:
        raise HTTPException(422, "File bukan zip yang valid")

    with arsip:
        anggota = arsip.infolist()
        if sum(a.file_size for a in anggota) > MAKS_ISI_ZIP_MB * 1024 * 1024:
            raise HTTPException(413, f"Isi zip terlalu besar, maksimal {MAKS_ISI_ZIP_MB} MB setelah diekstrak")
        for a in anggota:
            # tolak path berbahaya seperti ../../etc atau /etc (zip slip)
            jalur = PurePosixPath(a.filename)
            if jalur.is_absolute() or ".." in jalur.parts:
                raise HTTPException(422, "Zip berisi path yang tidak aman")

        with tempfile.TemporaryDirectory() as folder:
            arsip.extractall(folder)
            daftar_shp = sorted(Path(folder).rglob("*.shp"))
            if not daftar_shp:
                raise HTTPException(422, "Zip tidak berisi file .shp")
            try:
                return gpd.read_file(daftar_shp[0])
            except Exception:
                raise HTTPException(422, "File .shp tidak bisa dibaca (periksa .shx dan .dbf ikut di dalam zip)")


def siapkan_gdf(gdf: gpd.GeoDataFrame) -> tuple[gpd.GeoDataFrame, int | None]:
    """Validasi isi, buang geometri kosong, lalu samakan ke EPSG:4326."""
    if gdf.crs is None:
        raise HTTPException(422, "Sistem koordinat (CRS) tidak terbaca. Shapefile harus menyertakan file .prj")
    epsg_asal = gdf.crs.to_epsg()
    gdf = gdf[~(gdf.geometry.isna() | gdf.geometry.is_empty)]
    if len(gdf) == 0:
        raise HTTPException(422, "File tidak berisi fitur dengan geometri")
    if len(gdf) > MAKS_FITUR:
        raise HTTPException(422, f"Terlalu banyak fitur ({len(gdf)}), maksimal {MAKS_FITUR}")
    return gdf.to_crs(4326), epsg_asal


@router.post("/upload", status_code=201, dependencies=[Depends(wajib_kunci)])
async def upload_layer(
    file: UploadFile = File(...),
    nama: str = Form(..., min_length=1, max_length=100),
):
    """Upload .geojson / .json / .zip (Shapefile) menjadi layer baru.
    Alur: cek ekstensi -> baca file -> cek isi -> ubah ke EPSG:4326 -> simpan ke PostGIS.
    """
    nama_file = file.filename or ""
    ekstensi = Path(nama_file).suffix.lower()
    if ekstensi not in EKSTENSI_BOLEH:
        raise HTTPException(415, "Jenis file tidak didukung. Gunakan .geojson, .json, atau .zip (Shapefile)")

    isi = await baca_dengan_batas(file)
    gdf = baca_shapefile_zip(isi) if ekstensi == ".zip" else baca_geojson(isi)
    gdf, epsg_asal = siapkan_gdf(gdf)

    tipe = gdf.geom_type.unique()
    tipe_geom = tipe[0] if len(tipe) == 1 else "Campuran"
    fitur = json.loads(gdf.to_json(drop_id=True))["features"]

    # Dua INSERT dalam satu koneksi: berhasil semua atau batal semua
    with get_conn() as conn:
        layer_id = conn.execute(
            """INSERT INTO layer_upload (nama, nama_file, tipe_geom, jumlah_fitur, epsg_asal)
               VALUES (%s, %s, %s, %s, %s) RETURNING id""",
            (nama.strip(), nama_file[:200], tipe_geom, len(fitur), epsg_asal),
        ).fetchone()["id"]
        with conn.cursor() as cur:
            cur.executemany(
                """INSERT INTO fitur_upload (layer_id, properti, geom)
                   VALUES (%s, %s, ST_SetSRID(ST_GeomFromGeoJSON(%s), 4326))""",
                [(layer_id, Jsonb(f["properties"]), json.dumps(f["geometry"])) for f in fitur],
            )
    return {"id": layer_id, "nama": nama.strip(), "tipe_geom": tipe_geom,
            "jumlah_fitur": len(fitur), "epsg_asal": epsg_asal}


@router.get("")
def daftar_layer():
    """Daftar layer hasil upload, terbaru di atas."""
    with get_conn() as conn:
        return conn.execute(
            """SELECT id, nama, nama_file, tipe_geom, jumlah_fitur, epsg_asal, dibuat
               FROM layer_upload ORDER BY id DESC"""
        ).fetchall()


@router.get("/{layer_id}.geojson")
def layer_geojson(layer_id: int):
    """Isi satu layer sebagai FeatureCollection."""
    with get_conn() as conn:
        ada = conn.execute("SELECT 1 FROM layer_upload WHERE id = %s", (layer_id,)).fetchone()
        if not ada:
            raise HTTPException(404, "Layer tidak ditemukan")
        return conn.execute(
            """SELECT json_build_object(
                 'type', 'FeatureCollection',
                 'features', COALESCE(json_agg(json_build_object(
                   'type', 'Feature',
                   'geometry', ST_AsGeoJSON(geom)::json,
                   'properties', properti) ORDER BY id), '[]'::json)) AS fc
               FROM fitur_upload WHERE layer_id = %s""",
            (layer_id,),
        ).fetchone()["fc"]


@router.delete("/{layer_id}", dependencies=[Depends(wajib_kunci)])
def hapus_layer(layer_id: int):
    """Hapus layer. Fiturnya ikut terhapus (ON DELETE CASCADE)."""
    with get_conn() as conn:
        hasil = conn.execute("DELETE FROM layer_upload WHERE id = %s RETURNING id", (layer_id,)).fetchone()
    if not hasil:
        raise HTTPException(404, "Layer tidak ditemukan")
    return {"dihapus": layer_id}
