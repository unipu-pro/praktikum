"""main.py with APP_MESSAGE set, against a fake Secret Manager.

Like test_storage.py: httpx.MockTransport answers inside the test, the credentials and
the project are fake, so no network and no GCP account are needed.
"""
import base64
from types import SimpleNamespace

import httpx
import pytest
from fastapi.testclient import TestClient

import gcp
import main

client = TestClient(main.app)

PREFIX = "/v1/projects/test-project/secrets/"


class FakeSecretManager:
    """Secret Manager (access a version of a secret), in memory."""

    def __init__(self):
        self.versions = {
            "app-message/versions/1": "Pozdrav iz Secret Managera",
            "app-message/versions/2": "Nova poruka, verzija 2",
        }
        self.requests = []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if request.url.host != "secretmanager.googleapis.com":
            return httpx.Response(500, text=f"unexpected request {request.method} {request.url}")
        if request.headers.get("Authorization") != "Bearer test-token":
            return httpx.Response(401)
        path = request.url.path
        if request.method != "GET" or not path.startswith(PREFIX) or not path.endswith(":access"):
            return httpx.Response(404)
        key = path.removeprefix(PREFIX).removesuffix(":access")
        key = key.replace("/versions/latest", "/versions/2")
        if key not in self.versions:
            return httpx.Response(404, json={"error": {"code": 404, "status": "NOT_FOUND"}})
        data = base64.b64encode(self.versions[key].encode("utf-8")).decode("ascii")
        return httpx.Response(200, json={"name": key, "payload": {"data": data}})


@pytest.fixture
def secrets(monkeypatch):
    fake = FakeSecretManager()
    monkeypatch.setattr(gcp, "credentials", lambda: SimpleNamespace(token="test-token"))
    monkeypatch.setattr(gcp, "project", lambda: "test-project")
    monkeypatch.setattr(gcp, "http", httpx.Client(transport=httpx.MockTransport(fake)))
    return fake


def test_message_from_secret_version(secrets, monkeypatch):
    monkeypatch.setenv("APP_MESSAGE", "app-message:1")
    assert client.get("/").json()["message"] == "Pozdrav iz Secret Managera"


def test_pinned_version_decides(secrets, monkeypatch):
    monkeypatch.setenv("APP_MESSAGE", "app-message:2")
    assert client.get("/").json()["message"] == "Nova poruka, verzija 2"


def test_without_version_reads_latest(secrets, monkeypatch):
    monkeypatch.setenv("APP_MESSAGE", "app-message")
    assert client.get("/").json()["message"] == "Nova poruka, verzija 2"


def test_secret_is_read_once(secrets, monkeypatch):
    monkeypatch.setenv("APP_MESSAGE", "app-message:1")
    client.get("/")
    client.get("/")
    assert len(secrets.requests) == 1


def test_missing_secret_is_503(secrets, monkeypatch):
    monkeypatch.setenv("APP_MESSAGE", "app-no-such-secret:1")
    response = client.get("/")
    assert response.status_code == 503
    assert "app-no-such-secret:1" in response.json()["detail"]
