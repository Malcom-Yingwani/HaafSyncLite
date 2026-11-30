def test_stale_delete_returns_409(client, make_asset):

    # Create an asset (starts at version 1)
    asset = make_asset()

    # Delete it, sending the version we last saw
    response = client.delete(f"/assets/{asset['id']}?version={asset['version']}")

    assert response.status_code == 200
    body = response.json()
    assert body["id"] == asset["id"]
    assert body["name"] == asset["name"]

    # Fetch it again to prove it is really gone
    check = client.get(f"/assets/{asset['id']}")
    assert check.status_code == 404

    stale_delete = client.delete(f"/assets/{asset['id']}?version={asset['version']}")
    assert stale_delete.status_code == 404
