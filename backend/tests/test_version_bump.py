def test_update_asset_bumps_version(client, make_asset):
    # Arrange: a fresh asset, which starts at version 1
    asset = make_asset()

    # Act: update it, sending the version we last saw
    response = client.patch(
        f"/assets/{asset['id']}",
        json={"version": asset["version"], "status": "FAULT", "client_id": "test"},
    )

    # Assert: the write was accepted and the server bumped the version
    assert response.status_code == 200
    body = response.json()
    assert body["version"] == 2
    assert body["status"] == "FAULT"
