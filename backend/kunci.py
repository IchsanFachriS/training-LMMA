# kunci.py: Minggu 9 Sesi 2, hanya yang punya kunci yang boleh menambah, mengubah, dan menghapus data
import os
import secrets

from dotenv import load_dotenv
from fastapi import Header, HTTPException

load_dotenv()

API_KEY = os.getenv("API_KEY", "")


def wajib_kunci(x_api_key: str = Header(default="")):
    """Dipasang di endpoint POST, PUT, DELETE. Browser mengirim kuncinya lewat header X-API-Key."""
    if not API_KEY:
        raise HTTPException(503, "API_KEY belum diisi di file .env server")
    # compare_digest: membandingkan dengan waktu yang sama, supaya kunci tidak bisa ditebak dari lamanya balasan
    if not secrets.compare_digest(x_api_key.encode(), API_KEY.encode()):
        raise HTTPException(401, "Kunci akses salah atau belum diisi")
