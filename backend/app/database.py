"""SQLite connection handling and table creation.

We use Python's built-in `sqlite3` module directly (no ORM): the schema is one
table, so plain SQL is shorter and easier to explain than an ORM layer.
"""

import os
import sqlite3


def get_db_path():
    """Where the SQLite file lives.

    Read from the environment on every call (not at import time) so that
    Docker can point it at a volume and tests can point it at a temp file.
    """
    return os.environ.get("DATABASE_PATH", "haafsync.db")


def get_connection():
    """Open a new connection. One connection per request keeps threads safe."""
    conn = sqlite3.connect(get_db_path(), timeout=10)
    # Rows behave like dicts: row["name"] instead of row[1].
    conn.row_factory = sqlite3.Row
    return conn


def get_db():
    """FastAPI dependency: give each request a connection, always close it.

    Usage in a route:  def list_assets(db = Depends(get_db)): ...
    """
    conn = get_connection()
    try:
        yield conn
    finally:
        conn.close()


def init_db():
    """Create the assets table if it doesn't exist. Safe to call on every startup."""
    conn = get_connection()
    try:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS assets (
                id          TEXT PRIMARY KEY,
                name        TEXT NOT NULL,
                location    TEXT NOT NULL,
                status      TEXT NOT NULL
                            CHECK (status IN ('OK', 'WARNING', 'FAULT')),
                note        TEXT,
                version     INTEGER NOT NULL DEFAULT 1,
                updated_at  TEXT NOT NULL,
                updated_by  TEXT NOT NULL
            )
            """
        )
        conn.commit()
    finally:
        conn.close()
