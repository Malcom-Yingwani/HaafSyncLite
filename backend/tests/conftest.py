import pytest
from app.main import app
from fastapi.testclient import TestClient


@pytest.fixture
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("DATABASE_PATH", str(tmp_path / "test.db"))
    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def make_asset(client):
    """Returns a function that creates an asset through the API."""

    def _make_asset(name="Pump A", location="Bay 1", client_id="test", **extra):
        response = client.post(
            "/assets",
            json={"name": name, "location": location, "client_id": client_id, **extra},
        )
        assert response.status_code == 201
        return response.json()

    return _make_asset
