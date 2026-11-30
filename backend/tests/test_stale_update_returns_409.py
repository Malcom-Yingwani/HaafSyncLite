# Creates the asset neede for the test


def test_stale_update_returns_409(client, make_asset):
    asset = make_asset()
    original_version = asset["version"]

    # First client updates successfully, so the server moves to version 2
    first = client.patch(
        f"/assets/{asset['id']}",
        json={"version": original_version, "status": "FAULT", "client_id": "client-a"},
    )
    assert first.status_code == 200

    # Second client still has the old version, so it must be rejected
    response = client.patch(
        f"/assets/{asset['id']}",
        json={
            "version": original_version,
            "status": "WARNING",
            "client_id": "client-b",
        },
    )

    assert response.status_code == 409
    body = response.json()
    assert body["version"] == 2
    assert body["status"] == "FAULT"
    assert body["updated_by"] == "client-a"
