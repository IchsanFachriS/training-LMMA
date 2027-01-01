# Minggu 9 Sesi 2: tes otomatis. Jalankan dari folder backend: python -m pytest -v
# Setiap fungsi test_... adalah satu pertanyaan ya/tidak. "assert" = harus benar, kalau tidak tes gagal.
from fastapi.testclient import TestClient

import kunci
from main import app

client = TestClient(app)          # browser pura-pura: memanggil API tanpa menyalakan uvicorn
KUNCI_TES = "kunci-untuk-tes"
LOKASI = {"nama": "Lokasi Tes", "jenis": "gudang", "kapasitas": 10, "lng": 107.6, "lat": -6.9}


def test_aplikasi_dan_database_hidup():
    res = client.get("/api/health")
    assert res.status_code == 200


def test_daftar_lokasi_berupa_geojson():
    res = client.get("/api/lokasi")
    assert res.status_code == 200
    assert res.json()["type"] == "FeatureCollection"


def test_radius_minus_ditolak():
    res = client.get("/api/lokasi/terdekat?lng=107.6&lat=-6.9&radius_m=-5")
    assert res.status_code == 422


def test_raster_tile_adalah_gambar_png():
    res = client.get("/tile/raster/12/3272/2126.png")
    assert res.status_code == 200
    assert res.headers["content-type"] == "image/png"


def test_tile_di_luar_peta_404():
    res = client.get("/tile/raster/1/9/9.png")
    assert res.status_code == 404


def test_tambah_lokasi_tanpa_kunci_ditolak(monkeypatch):
    monkeypatch.setattr(kunci, "API_KEY", KUNCI_TES)
    res = client.post("/api/lokasi", json=LOKASI)
    assert res.status_code == 401


def test_tambah_lalu_hapus_lokasi_dengan_kunci(monkeypatch):
    monkeypatch.setattr(kunci, "API_KEY", KUNCI_TES)
    header = {"X-API-Key": KUNCI_TES}

    res = client.post("/api/lokasi", json=LOKASI, headers=header)
    assert res.status_code == 201
    lokasi_id = res.json()["properties"]["id"]

    res = client.delete(f"/api/lokasi/{lokasi_id}", headers=header)   # bersihkan data tes
    assert res.status_code == 204
