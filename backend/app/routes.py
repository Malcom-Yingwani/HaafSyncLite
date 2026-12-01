"""REST endpoints for assets.

This file only deals with HTTP: it receives requests, calls crud.py, and turns
crud's exceptions into the right status codes (404, 409, 422).
The sync rules live in crud.py.
"""

from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from fastapi.responses import JSONResponse

from . import crud
from .database import get_db
from .models import Asset, AssetCreate, AssetEvent, AssetUpdate
from .realtime import manager

router = APIRouter()

# Shown in the /docs page so the API describes its own error responses.
ERROR_RESPONSES = {
    404: {"description": "Asset not found"},
    409: {
        "description": "Stale version. The body is the current record: "
        "show it to the user and let them retry.",
        "model": Asset,
    },
}


def conflict_response(conflict: crud.VersionConflict) -> JSONResponse:
    """Build the 409 response. The body is the current record itself.

    mode="json" converts the UUID and datetime into plain text for JSON.
    """
    return JSONResponse(
        status_code=409,
        content=conflict.current.model_dump(mode="json"),
    )


@router.get("/assets")
def list_assets(db=Depends(get_db)) -> list[Asset]:
    return crud.list_assets(db)


@router.get("/assets/{asset_id}", responses={404: ERROR_RESPONSES[404]})
def get_asset(asset_id: UUID, db=Depends(get_db)) -> Asset:
    asset = crud.get_asset(db, asset_id)
    if asset is None:
        raise HTTPException(status_code=404, detail="Asset not found")
    return asset


@router.post("/assets", status_code=201)
def create_asset(
    data: AssetCreate,
    background_tasks: BackgroundTasks,
    db=Depends(get_db),
) -> Asset:

    asset = crud.create_asset(db, data)
    background_tasks.add_task(
        manager.broadcast, AssetEvent(type="created", asset=asset)
    )
    return asset


@router.patch("/assets/{asset_id}", response_model=Asset, responses=ERROR_RESPONSES)
def update_asset(
    asset_id: UUID,
    data: AssetUpdate,
    background_tasks: BackgroundTasks,
    db=Depends(get_db),
) -> Asset | JSONResponse:

    try:
        asset = crud.update_asset(db, asset_id, data)
    except crud.AssetNotFound:
        raise HTTPException(status_code=404, detail="Asset not found")
    except crud.VersionConflict as conflict:
        return conflict_response(conflict)
    except ValueError as error:
        raise HTTPException(status_code=422, detail=str(error))

    background_tasks.add_task(
        manager.broadcast, AssetEvent(type="updated", asset=asset)
    )
    return asset


@router.delete("/assets/{asset_id}", response_model=Asset, responses=ERROR_RESPONSES)
def delete_asset(
    asset_id: UUID, version: int, background_tasks: BackgroundTasks, db=Depends(get_db)
) -> Asset | JSONResponse:
    try:
        asset = crud.delete_asset(db, asset_id, version)
    except crud.AssetNotFound:
        raise HTTPException(status_code=404, detail="Asset not found")
    except crud.VersionConflict as conflict:
        return conflict_response(conflict)

    background_tasks.add_task(
        manager.broadcast, AssetEvent(type="deleted", asset=asset)
    )
    return asset
