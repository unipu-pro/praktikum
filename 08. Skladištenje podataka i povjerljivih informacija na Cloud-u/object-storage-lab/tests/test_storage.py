"""storage.py with GCS_BUCKET set, against a fake Cloud Storage.

httpx.MockTransport answers the app's requests inside the test, so the tests need no
network, no bucket and no GCP account (and they run the same way in GitHub Actions).
Finding credentials is google-auth's job (ADC, gcp.py): the tests replace them with fake ones.
"""
from types import SimpleNamespace

import httpx
import pytest
from fastapi.testclient import TestClient

import gcp
import main

client = TestClient(main.app)

BUCKET = "test-bucket"
ACCOUNT = "praktikum-app@test-project.iam.gserviceaccount.com"
FAKE_CREDENTIALS = SimpleNamespace(token="test-token", service_account_email=ACCOUNT)


class FakeStorage:
    """Cloud Storage (PUT and GET of objects), in memory."""

    def __init__(self):
        self.objects = {}      # "bucket/object" -> bytes
        self.requests = []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if request.url.host != "storage.googleapis.com":
            return httpx.Response(500, text=f"unexpected request {request.method} {request.url}")
        if request.headers.get("Authorization") != "Bearer test-token":
            return httpx.Response(401)
        path = request.url.path.lstrip("/")
        if request.method == "PUT":
            self.objects[path] = request.content
            return httpx.Response(200)
        if request.method == "GET":
            if path not in self.objects:
                return httpx.Response(404, text="<Error><Code>NoSuchKey</Code></Error>")
            return httpx.Response(200, content=self.objects[path])
        return httpx.Response(405)


@pytest.fixture
def gcs(monkeypatch):
    fake = FakeStorage()
    monkeypatch.setenv("GCS_BUCKET", BUCKET)
    monkeypatch.setenv("APP_USER", "ana")
    monkeypatch.setattr(gcp, "credentials", lambda: FAKE_CREDENTIALS)
    monkeypatch.setattr(gcp, "http", httpx.Client(transport=httpx.MockTransport(fake)))
    return fake


def test_write_puts_object_under_user_prefix(gcs):
    response = client.get("/write/hello", params={"text": "Pozdrav, bucket!"})
    assert response.status_code == 200
    assert response.json() == {"name": "hello", "bytes": len("Pozdrav, bucket!".encode())}
    assert gcs.objects == {f"{BUCKET}/ana/hello.txt": "Pozdrav, bucket!".encode()}


def test_write_then_read(gcs):
    client.get("/write/hello", params={"text": "čćžšđ"})
    assert client.get("/read/hello").json() == {"name": "hello", "content": "čćžšđ"}


def test_read_missing_object_is_404(gcs):
    assert client.get("/read/nothing-here").status_code == 404


def test_requests_carry_the_token(gcs):
    client.get("/write/hello", params={"text": "x"})
    put = [r for r in gcs.requests if r.method == "PUT"][0]
    assert put.headers["Authorization"] == "Bearer test-token"
    assert put.headers["Content-Type"].startswith("text/plain")


def test_storage_info_shows_bucket_and_account(gcs):
    assert client.get("/storage").json() == {
        "backend": "gcs",
        "location": f"https://storage.googleapis.com/{BUCKET}/ana/",
        "identity": ACCOUNT,
    }


def test_without_bucket_files_stay_local(monkeypatch, tmp_path):
    monkeypatch.setenv("DATA_DIR", str(tmp_path))
    assert client.get("/storage").json() == {"backend": "local", "location": str(tmp_path)}
    client.get("/write/hello", params={"text": "lokalno"})
    assert (tmp_path / "hello.txt").read_text(encoding="utf-8") == "lokalno"
