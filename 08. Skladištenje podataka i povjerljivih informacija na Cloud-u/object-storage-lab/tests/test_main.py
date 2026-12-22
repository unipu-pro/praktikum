import pytest
from fastapi.testclient import TestClient

import main

client = TestClient(main.app)


@pytest.fixture
def data_dir(tmp_path, monkeypatch):
    """Point the app at an empty temporary directory instead of /data."""
    monkeypatch.setenv("DATA_DIR", str(tmp_path))
    return tmp_path


def test_index_returns_app_user(monkeypatch):
    monkeypatch.setenv("APP_USER", "ana")
    response = client.get("/")
    assert response.status_code == 200
    assert response.json()["user"] == "ana"


def test_index_without_app_user_says_unknown(monkeypatch):
    monkeypatch.delenv("APP_USER", raising=False)
    assert client.get("/").json()["user"] == "unknown"


def test_index_returns_default_message_without_secret():
    assert client.get("/").json()["message"] == main.MESSAGE


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_write_then_read(data_dir):
    response = client.get("/write/hello", params={"text": "Pozdrav, VM!"})
    assert response.status_code == 200
    assert response.json() == {"name": "hello", "bytes": len("Pozdrav, VM!".encode())}
    assert (data_dir / "hello.txt").read_text(encoding="utf-8") == "Pozdrav, VM!"
    assert client.get("/read/hello").json() == {"name": "hello", "content": "Pozdrav, VM!"}


def test_read_missing_file_is_404(data_dir):
    assert client.get("/read/nothing-here").status_code == 404


def test_write_rejects_bad_name(data_dir):
    assert client.get("/write/Bad.Name", params={"text": "x"}).status_code == 422
    assert client.get("/read/..%2Fetc").status_code in (404, 422)
    assert list(data_dir.iterdir()) == []


def test_write_needs_text(data_dir):
    assert client.get("/write/hello").status_code == 422
