# Backend API untuk aplikasi mobile "Capture Your Moment"
# Dibangun dengan FastAPI, SQLite (sqlite3 bawaan), dan Uvicorn.

from contextlib import asynccontextmanager
from datetime import datetime, timezone
import hashlib
import hmac
import os
from pathlib import Path
import secrets
import sqlite3
from typing import Optional
import uuid

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, Query, Request, UploadFile, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

# Konfigurasi path database dan folder upload
BASE_DIR = Path(__file__).resolve().parent
DB_PATH = BASE_DIR / "moments.db"
UPLOAD_DIR = BASE_DIR / "uploads"

# Batas ukuran dan tipe file foto yang diizinkan (maks 5 MB, hanya JPG/PNG)
MAX_PHOTO_SIZE = 5 * 1024 * 1024
ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png"}
ALLOWED_CONTENT_TYPES = {"image/jpeg", "image/jpg", "image/png"}


# --- Utilitas Waktu & Database ---

def utc_now_iso() -> str:
    """Mengembalikan timestamp UTC saat ini dalam format ISO 8601."""
    return datetime.now(timezone.utc).isoformat()


def get_db_connection() -> sqlite3.Connection:
    """Membuka koneksi SQLite dengan Row factory dan foreign_keys aktif."""
    conn = sqlite3.connect(DB_PATH, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn


def init_db() -> None:
    """Membuat tabel users, moments, dan index jika belum ada."""
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    with get_db_connection() as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT UNIQUE NOT NULL,
                password_hash TEXT NOT NULL,
                token TEXT,
                created_at TEXT NOT NULL
            );
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS moments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                caption TEXT NOT NULL,
                mood TEXT,
                color TEXT,
                photo_path TEXT,
                latitude REAL,
                longitude REAL,
                address TEXT,
                device_info TEXT,
                is_public INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );
            """
        )
        # Index pada updated_at untuk mempercepat query sinkronisasi/pengurutan
        conn.execute(
            "CREATE INDEX IF NOT EXISTS idx_moments_updated_at ON moments(updated_at);"
        )
        conn.commit()


# --- Utilitas Keamanan Password (PBKDF2 + Salt) ---

def hash_password(password: str) -> str:
    """Menghasilkan hash password menggunakan PBKDF2-HMAC-SHA256 dengan salt acak."""
    salt = os.urandom(16).hex()
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), 100_000)
    return f"{salt}${dk.hex()}"


def verify_password(password: str, stored_hash: str) -> bool:
    """Memverifikasi password terhadap hash yang tersimpan secara aman."""
    try:
        salt, expected_hex = stored_hash.split("$", 1)
    except ValueError:
        return False
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), 100_000)
    return hmac.compare_digest(dk.hex(), expected_hex)


# --- Siklus Hidup Aplikasi & Konfigurasi FastAPI ---

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Inisialisasi database dan folder uploads saat server mulai."""
    init_db()
    yield


app = FastAPI(title="Capture Your Moment API", version="1.0.0", lifespan=lifespan)

# Aktifkan CORS untuk semua origin (kebutuhan pengembangan mobile/web)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Pastikan folder uploads ada lalu mount sebagai static files di /uploads
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=str(UPLOAD_DIR)), name="uploads")


# --- Penanganan Error JSON yang Jelas ---

@app.exception_handler(HTTPException)
async def http_exception_handler(request: Request, exc: HTTPException):
    """Mengembalikan error HTTP dalam format JSON yang konsisten."""
    return JSONResponse(status_code=exc.status_code, content={"error": exc.detail})


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError):
    """Mengubah error validasi FastAPI (422) menjadi 400 dengan pesan JSON yang jelas."""
    first_err = exc.errors()[0] if exc.errors() else {}
    loc = ".".join(str(x) for x in first_err.get("loc", []) if x != "body")
    msg = first_err.get("msg", "Input tidak valid")
    detail = f"{loc}: {msg}" if loc else msg
    return JSONResponse(status_code=status.HTTP_400_BAD_REQUEST, content={"error": detail})


# --- Skema Request JSON ---

class AuthRequest(BaseModel):
    username: str
    password: str


class MomentUpdateRequest(BaseModel):
    caption: Optional[str] = None
    mood: Optional[str] = None
    is_public: Optional[bool] = None


# --- Dependency Autentikasi Bearer Token ---

def _extract_bearer_token(authorization: Optional[str]) -> Optional[str]:
    """Mengambil token dari header 'Authorization: Bearer <token>'."""
    if not authorization:
        return None
    parts = authorization.split(" ", 1)
    if len(parts) != 2 or parts[0].lower() != "bearer" or not parts[1].strip():
        return None
    return parts[1].strip()


def get_current_user(authorization: Optional[str] = Header(default=None)) -> sqlite3.Row:
    """Memvalidasi Bearer token dan mengembalikan data user; 401 jika tidak valid."""
    token = _extract_bearer_token(authorization)
    if not token:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Token autentikasi tidak ditemukan atau format salah")

    with get_db_connection() as conn:
        user = conn.execute(
            "SELECT id, username, created_at FROM users WHERE token = ?",
            (token,),
        ).fetchone()

    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Token tidak valid atau sudah kedaluwarsa")
    return user


def get_optional_user(authorization: Optional[str] = Header(default=None)) -> Optional[sqlite3.Row]:
    """Mengambil user jika token dikirim dan valid; mengembalikan None jika tanpa header."""
    if not authorization:
        return None
    return get_current_user(authorization)


# --- Helper Format Response & File Foto ---

def build_photo_url(request: Request, photo_path: Optional[str]) -> Optional[str]:
    """Membentuk URL lengkap untuk foto agar bisa langsung dipakai oleh Image.network di Flutter."""
    if not photo_path:
        return None
    base_url = str(request.base_url).rstrip("/")
    filename = Path(photo_path).name
    return f"{base_url}/uploads/{filename}"


def serialize_moment(request: Request, row: sqlite3.Row, include_author: bool = False) -> dict:
    """Mengubah baris tabel moments menjadi dictionary JSON."""
    data = {
        "id": row["id"],
        "user_id": row["user_id"],
        "caption": row["caption"],
        "mood": row["mood"],
        "color": row["color"],
        "photo_url": build_photo_url(request, row["photo_path"]),
        "latitude": row["latitude"],
        "longitude": row["longitude"],
        "address": row["address"],
        "device_info": row["device_info"],
        "is_public": bool(row["is_public"]),
        "created_at": row["created_at"],
        "updated_at": row["updated_at"],
    }
    if include_author and "username" in row.keys():
        data["username"] = row["username"]
    return data


def parse_bool_flag(value: Optional[str]) -> int:
    """Mengonversi nilai form is_public (true/false/1/0) menjadi 1 atau 0."""
    if value is None:
        return 0
    normalized = str(value).strip().lower()
    if normalized in {"1", "true", "yes", "on"}:
        return 1
    if normalized in {"0", "false", "no", "off", ""}:
        return 0
    raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Nilai is_public harus berupa boolean (true/false atau 1/0)")


def delete_photo_file(photo_path: Optional[str]) -> None:
    """Menghapus file foto fisik di folder uploads jika ada."""
    if not photo_path:
        return
    file_path = UPLOAD_DIR / Path(photo_path).name
    if file_path.exists() and file_path.is_file():
        file_path.unlink()


# --- Endpoint Health Check ---

@app.get("/health")
def health_check():
    """Endpoint sederhana untuk tombol 'Test Connection' di aplikasi mobile."""
    return {"status": "ok"}


# --- Endpoint Autentikasi ---

@app.post("/auth/register", status_code=status.HTTP_201_CREATED)
def register(payload: AuthRequest):
    """Mendaftarkan user baru dengan validasi panjang username & password."""
    username = payload.username.strip()
    password = payload.password

    if len(username) < 3:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Username minimal 3 karakter")
    if len(password) < 6:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Password minimal 6 karakter")

    password_hash = hash_password(password)
    now = utc_now_iso()

    with get_db_connection() as conn:
        existing = conn.execute("SELECT id FROM users WHERE username = ?", (username,)).fetchone()
        if existing:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Username sudah digunakan")

        cursor = conn.execute(
            "INSERT INTO users (username, password_hash, created_at) VALUES (?, ?, ?)",
            (username, password_hash, now),
        )
        conn.commit()
        user_id = cursor.lastrowid

    return {"id": user_id, "username": username, "created_at": now}


@app.post("/auth/login")
def login(payload: AuthRequest):
    """Memverifikasi kredensial user dan menghasilkan token acak baru."""
    username = payload.username.strip()
    password = payload.password

    with get_db_connection() as conn:
        user = conn.execute(
            "SELECT id, username, password_hash FROM users WHERE username = ?",
            (username,),
        ).fetchone()

        if not user or not verify_password(password, user["password_hash"]):
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Username atau password salah")

        token = secrets.token_hex(32)
        conn.execute("UPDATE users SET token = ? WHERE id = ?", (token, user["id"]))
        conn.commit()

    return {"token": token, "username": user["username"]}


# --- Endpoint Moments (CRUD) ---

@app.get("/moments")
def list_my_moments(request: Request, current_user: sqlite3.Row = Depends(get_current_user)):
    """Mengambil semua moment milik user yang sedang login, diurutkan dari yang terbaru."""
    with get_db_connection() as conn:
        rows = conn.execute(
            """
            SELECT * FROM moments
            WHERE user_id = ?
            ORDER BY created_at DESC, id DESC
            """,
            (current_user["id"],),
        ).fetchall()

    return [serialize_moment(request, row) for row in rows]


@app.post("/moments", status_code=status.HTTP_201_CREATED)
async def create_moment(
    request: Request,
    caption: str = Form(...),
    mood: Optional[str] = Form(default=None),
    color: Optional[str] = Form(default=None),
    latitude: Optional[float] = Form(default=None),
    longitude: Optional[float] = Form(default=None),
    address: Optional[str] = Form(default=None),
    device_info: Optional[str] = Form(default=None),
    is_public: Optional[str] = Form(default="0"),
    photo: Optional[UploadFile] = File(default=None),
    current_user: sqlite3.Row = Depends(get_current_user),
):
    """Membuat moment baru (kartu teks berwarna atau dengan foto JPG/PNG maks 5 MB)."""
    cleaned_caption = caption.strip()
    if len(cleaned_caption) < 3:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Caption minimal 3 karakter")

    is_public_int = parse_bool_flag(is_public)
    saved_filename: Optional[str] = None

    # Validasi dan simpan file foto jika diunggah
    if photo is not None and photo.filename:
        ext = Path(photo.filename).suffix.lower()
        content_type = (photo.content_type or "").lower()

        if ext not in ALLOWED_EXTENSIONS or (content_type and content_type not in ALLOWED_CONTENT_TYPES):
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Format foto harus JPG atau PNG")

        file_bytes = await photo.read()
        if len(file_bytes) > MAX_PHOTO_SIZE:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Ukuran foto maksimal 5 MB")

        # Normalisasi ekstensi .jpeg -> .jpg dan gunakan nama UUID
        normalized_ext = ".jpg" if ext == ".jpeg" else ext
        saved_filename = f"{uuid.uuid4().hex}{normalized_ext}"
        target_path = UPLOAD_DIR / saved_filename
        target_path.write_bytes(file_bytes)

    now = utc_now_iso()
    with get_db_connection() as conn:
        cursor = conn.execute(
            """
            INSERT INTO moments (
                user_id, caption, mood, color, photo_path,
                latitude, longitude, address, device_info,
                is_public, created_at, updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                current_user["id"],
                cleaned_caption,
                mood,
                color,
                saved_filename,
                latitude,
                longitude,
                address,
                device_info,
                is_public_int,
                now,
                now,
            ),
        )
        conn.commit()
        moment_id = cursor.lastrowid
        row = conn.execute("SELECT * FROM moments WHERE id = ?", (moment_id,)).fetchone()

    return serialize_moment(request, row)


@app.get("/moments/{moment_id}")
def get_moment(
    moment_id: int,
    request: Request,
    current_user: Optional[sqlite3.Row] = Depends(get_optional_user),
):
    """Mengambil detail satu moment (hanya pemilik jika privat, atau siapa saja jika publik)."""
    with get_db_connection() as conn:
        row = conn.execute("SELECT * FROM moments WHERE id = ?", (moment_id,)).fetchone()

    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Moment tidak ditemukan")

    if row["is_public"] == 0:
        if not current_user:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Autentikasi diperlukan untuk melihat moment privat")
        if row["user_id"] != current_user["id"]:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda tidak memiliki akses ke moment ini")

    return serialize_moment(request, row)


@app.put("/moments/{moment_id}")
def update_moment(
    moment_id: int,
    payload: MomentUpdateRequest,
    request: Request,
    current_user: sqlite3.Row = Depends(get_current_user),
):
    """Memperbarui caption, mood, atau status is_public milik user sendiri."""
    with get_db_connection() as conn:
        row = conn.execute("SELECT * FROM moments WHERE id = ?", (moment_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Moment tidak ditemukan")

        if row["user_id"] != current_user["id"]:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda hanya dapat mengubah moment milik sendiri")

        new_caption = row["caption"]
        if payload.caption is not None:
            cleaned = payload.caption.strip()
            if len(cleaned) < 3:
                raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Caption minimal 3 karakter")
            new_caption = cleaned

        new_mood = row["mood"] if payload.mood is None else payload.mood
        new_is_public = row["is_public"] if payload.is_public is None else (1 if payload.is_public else 0)
        now = utc_now_iso()

        conn.execute(
            """
            UPDATE moments
            SET caption = ?, mood = ?, is_public = ?, updated_at = ?
            WHERE id = ?
            """,
            (new_caption, new_mood, new_is_public, now, moment_id),
        )
        conn.commit()
        updated_row = conn.execute("SELECT * FROM moments WHERE id = ?", (moment_id,)).fetchone()

    return serialize_moment(request, updated_row)


@app.delete("/moments/{moment_id}")
def delete_moment(moment_id: int, current_user: sqlite3.Row = Depends(get_current_user)):
    """Menghapus moment beserta file fotonya (khusus pemilik)."""
    with get_db_connection() as conn:
        row = conn.execute("SELECT * FROM moments WHERE id = ?", (moment_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Moment tidak ditemukan")

        if row["user_id"] != current_user["id"]:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Anda hanya dapat menghapus moment milik sendiri")

        photo_path = row["photo_path"]
        conn.execute("DELETE FROM moments WHERE id = ?", (moment_id,))
        conn.commit()

    delete_photo_file(photo_path)
    return {"message": "Moment berhasil dihapus", "id": moment_id}


# --- Endpoint Explore Publik ---

@app.get("/explore")
def explore_public_moments(
    request: Request,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
):
    """Mengambil moment publik dari semua user beserta username pembuatnya dengan pagination."""
    with get_db_connection() as conn:
        rows = conn.execute(
            """
            SELECT m.*, u.username
            FROM moments m
            JOIN users u ON u.id = m.user_id
            WHERE m.is_public = 1
            ORDER BY m.created_at DESC, m.id DESC
            LIMIT ? OFFSET ?
            """,
            (limit, offset),
        ).fetchall()

    return [serialize_moment(request, row, include_author=True) for row in rows]
