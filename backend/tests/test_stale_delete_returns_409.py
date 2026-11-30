def test_stale_delete_returns_409(client, make_asset):

    asset = make_asset()
    original_version = asset["version"]

    first = client.patch(
        f"/assets/{asset['id']}",
        json={"version": asset["version"], "status": "FAULT", "client_id": "client-a"},
    )
    assert first.status_code == 200

    delete_response = client.delete(f"/assets/{asset['id']}?version={original_version}")
    assert delete_response.status_code == 409
    body = delete_response.json()
    assert body["version"] == 2

    check = client.get(f"/assets/{asset['id']}")
    assert check.status_code == 200
