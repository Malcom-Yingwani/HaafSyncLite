"""Insert the 5 sample assets the brief asks for."""

import uuid
from datetime import UTC, datetime

from .database import get_connection

SAMPLE_ASSETS = [
    ("Conveyor Belt A", "Plant 1 - Line 1", "OK", None),
    ("Hydraulic Press 2", "Plant 1 - Line 2", "WARNING", "Oil pressure slightly low"),
    ("Air Compressor C", "Utility Room", "OK", None),
    ("CNC Lathe 4", "Workshop B", "FAULT", "Spindle motor tripped"),
    ("Cooling Pump 7", "Plant 2 - Roof", "OK", "Serviced last week"),
]


def seed_if_empty():
    """Add the sample assets, but only if the table has no rows yet.

    This keeps restarts safe: the data isn't duplicated, and edits made by
    users aren't overwritten.
    """
    conn = get_connection()
    try:
        (count,) = conn.execute("SELECT COUNT(*) FROM assets").fetchone()
        if count > 0:
            return

        now = datetime.now(UTC).isoformat()
        conn.executemany(
            """
            INSERT INTO assets
                (id, name, location, status, note, version, updated_at, updated_by)
            VALUES (?, ?, ?, ?, ?, 1, ?, 'seed')
            """,
            [
                (str(uuid.uuid4()), name, location, status, note, now)
                for name, location, status, note in SAMPLE_ASSETS
            ],
        )
        conn.commit()
    finally:
        conn.close()
