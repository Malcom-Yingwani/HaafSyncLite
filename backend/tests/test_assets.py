# Tests whether an asset is succesfully and correctly created
def test_create_asset(client):
    response = client.post(
        "/assets",
        json={"name": "Pump A", "location": "Bay 1", "client_id": "test"},
    )
    assert response.status_code == 201
    body = response.json()
    assert body["name"] == "Pump A"
    assert body["version"] == 1
    assert body["status"] == "OK"
