import threading

import pytest
from fastapi.testclient import TestClient

from app import main


@pytest.fixture()
def client(tmp_path):
    # A file-backed sqlite DB (not :memory:) so threads in the race test share state.
    main.init_engine(f"sqlite:///{tmp_path}/test.db")
    with TestClient(main.app) as c:
        yield c


BODY = {"from_account": "A-1", "to_account": "B-2", "amount_cents": 2500, "currency": "CAD"}


def post(client, key="key-00000001", body=None):
    return client.post("/payments", json=body or BODY, headers={"Idempotency-Key": key})


def test_health(client):
    assert client.get("/health").json() == {"status": "ok"}


def test_ready_checks_database(client):
    assert client.get("/ready").status_code == 200


def test_create_payment(client):
    r = post(client)
    assert r.status_code == 201
    data = r.json()
    assert data["amount_cents"] == 2500
    assert data["status"] == "COMPLETED"
    assert client.get(f"/payments/{data['id']}").json()["id"] == data["id"]


def test_retry_with_same_key_does_not_post_twice(client):
    first = post(client)
    second = post(client)
    assert first.status_code == 201
    assert second.status_code == 200
    assert second.headers["Idempotent-Replay"] == "true"
    assert first.json()["id"] == second.json()["id"]


def test_same_key_different_body_is_rejected(client):
    post(client)
    r = post(client, body={**BODY, "amount_cents": 9999})
    assert r.status_code == 409


def test_different_keys_create_different_payments(client):
    a = post(client, key="key-aaaaaaaa")
    b = post(client, key="key-bbbbbbbb")
    assert a.json()["id"] != b.json()["id"]


def test_missing_idempotency_key_is_rejected(client):
    assert client.post("/payments", json=BODY).status_code == 422


@pytest.mark.parametrize("amount", [0, -5])
def test_non_positive_amount_rejected(client, amount):
    assert post(client, body={**BODY, "amount_cents": amount}).status_code == 422


def test_unknown_payment_is_404(client):
    assert client.get("/payments/does-not-exist").status_code == 404


def test_concurrent_requests_with_same_key_create_one_payment(client):
    """The property that matters: a race on one key produces exactly one row."""
    results = []

    def worker():
        results.append(post(client, key="key-race-0001"))

    threads = [threading.Thread(target=worker) for _ in range(8)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

    ids = {r.json()["id"] for r in results if r.status_code in (200, 201)}
    assert len(ids) == 1, f"expected one payment, got {ids}"
    assert sum(r.status_code == 201 for r in results) == 1
