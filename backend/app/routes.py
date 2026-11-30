from fastapi import APIRouter, Depends

from . import crud
from .database import get_db
from .models import Asset

router = APIRouter()
DB_DEPENDENCY = Depends(get_db)


@router.get("/assets", response_model=list[Asset])
def list_assets(db=DB_DEPENDENCY):
    return crud.list_assets(db)
