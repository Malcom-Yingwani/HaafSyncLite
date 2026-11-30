"""All database operations for assets"""

import uuid
from datetime import UTC, datetime
from enum import Enum

from .models import Asset, AssetCreate, AssetUpdate


class AssetNotFound(Exception):
    """No asset with that id exists."""


class VersionConflict(Exception):
    """The client's version is stale. Carries the current record for the 409 body."""

    def __init__(self, current):
        super().__init__("Version conflict")
        self.current = current


# Fields a PATCH is allowed to change. Using a fixed list (rather than
# whatever the client sends) means column names in the SQL below can never
# come from user input.
UPDATABLE_FIELDS = ["name", "location", "status", "note"]
# These columns are NOT NULL in the database, so they can't be set to null.
REQUIRED_FIELDS = ["name", "location", "status"]


def now_utc():
    return datetime.now(UTC).isoformat()


def row_to_asset(row):
    """Turn a database row into an Asset model."""
    return Asset(**dict(row))


def list_assets(db):
    rows = db.execute("SELECT * FROM assets ORDER BY name").fetchall()
    return [row_to_asset(row) for row in rows]


def get_asset(db, asset_id):
    """Return the Asset, or None if it doesn't exist."""
    row = db.execute("SELECT * FROM assets WHERE id = ?", (str(asset_id),)).fetchone()
    if row is None:
        return None
    return row_to_asset(row)


def create_asset(db, data: AssetCreate):
    """Insert a new asset. It always starts at version 1."""
    asset_id = str(uuid.uuid4())
    db.execute(
        """
        INSERT INTO assets
            (id, name, location, status, note, version, updated_at, updated_by)
        VALUES (?, ?, ?, ?, ?, 1, ?, ?)
        """,
        (
            asset_id,
            data.name,
            data.location,
            data.status.value,
            data.note,
            now_utc(),
            data.client_id,
        ),
    )
    db.commit()
    return get_asset(db, asset_id)


def raise_not_found_or_conflict(db, asset_id):
    """Called when a guarded write changed 0 rows. Work out why and raise it.

    Either the asset doesn't exist (404), or it exists but its version isn't
    the one the client sent (409, including the current record so the client
    can show it and let the user retry).
    """
    current = get_asset(db, asset_id)
    if current is None:
        raise AssetNotFound()
    raise VersionConflict(current)


def update_asset(db, asset_id, data: AssetUpdate):
    """Apply a partial update, but only if the client's version is current.

    The version check and the write happen in ONE SQL statement:
        UPDATE ... SET ..., version = version + 1 WHERE id = ? AND version = ?
    SQLite runs it atomically, so if two clients race, only one can match
    the version. The loser changes 0 rows and gets a 409.
    """
    # Only the fields the client actually sent. This is how we tell
    # "don't touch note" (not sent) apart from "clear note" (sent as null).
    changes = data.model_dump(exclude_unset=True)
    changes = {k: v for k, v in changes.items() if k in UPDATABLE_FIELDS}

    if not changes:
        raise ValueError("Send at least one field to change")
    for field in REQUIRED_FIELDS:
        if field in changes and changes[field] is None:
            raise ValueError(f"{field} cannot be null")

    # Enums are stored as their plain text value.
    for key, value in changes.items():
        if isinstance(value, Enum):
            changes[key] = value.value

    set_parts = [f"{field} = ?" for field in changes]
    set_parts += ["version = version + 1", "updated_at = ?", "updated_by = ?"]

    values = list(changes.values())
    values += [now_utc(), data.client_id, str(asset_id), data.version]

    cursor = db.execute(
        f"UPDATE assets SET {', '.join(set_parts)} WHERE id = ? AND version = ?",
        values,
    )
    db.commit()

    if cursor.rowcount == 0:
        raise_not_found_or_conflict(db, asset_id)

    return get_asset(db, asset_id)


def delete_asset(db, asset_id, version):
    """Delete an asset, but only if the client's version is current.

    Returns the asset as it was just before deletion, so it can be broadcast
    to other clients. Deleting with a stale version is also a 409.
    """
    existing = get_asset(db, asset_id)
    if existing is None:
        raise AssetNotFound()

    cursor = db.execute(
        "DELETE FROM assets WHERE id = ? AND version = ?",
        (str(asset_id), version),
    )
    db.commit()

    if cursor.rowcount == 0:
        raise_not_found_or_conflict(db, asset_id)

    return existing
