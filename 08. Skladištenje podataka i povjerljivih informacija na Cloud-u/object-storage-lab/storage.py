"""Where the app keeps its text files.

  local  files in the directory DATA_DIR (/data in the container): tests and the laptop
  gcs    objects in the Cloud Storage bucket GCS_BUCKET, named <APP_USER>/<name>.txt,
         as soon as GCS_BUCKET is set (on the course VM the instructor's compose override
         sets it)

Cloud Storage is a web service: we PUT an object to write it and GET it to read it,
https://storage.googleapis.com/<bucket>/<object>, with the app's token from Application
Default Credentials (gcp.py): on the VM the service account praktikum-app, which may read
and write objects in the course bucket and nothing else.
"""
import os
from pathlib import Path

import gcp

GCS_URL = "https://storage.googleapis.com"


def backend() -> str:
    """Return "gcs" if a bucket is configured, otherwise "local"."""
    return "gcs" if os.environ.get("GCS_BUCKET") else "local"


def data_dir() -> Path:
    """Return the directory that holds the files (backend local)."""
    return Path(os.environ.get("DATA_DIR", "/data"))


def object_url(name: str) -> str:
    """Return the URL of the object <APP_USER>/<name>.txt in the bucket GCS_BUCKET."""
    bucket = os.environ["GCS_BUCKET"]
    user = os.environ.get("APP_USER", "unknown")
    return f"{GCS_URL}/{bucket}/{user}/{name}.txt"


# ---------------------------------------------------------------- the two functions main.py uses

def write_text(name: str, text: str) -> int:
    """Write text to <name>.txt and return its size in bytes."""
    data = text.encode("utf-8")
    if backend() == "gcs":
        response = gcp.http.put(
            object_url(name),
            content=data,
            headers=gcp.auth_headers() | {"Content-Type": "text/plain; charset=utf-8"},
        )
        response.raise_for_status()
    else:
        (data_dir() / f"{name}.txt").write_bytes(data)
    return len(data)


def read_text(name: str) -> str:
    """Return the content of <name>.txt; raise FileNotFoundError if it does not exist."""
    if backend() == "gcs":
        response = gcp.http.get(object_url(name), headers=gcp.auth_headers())
        if response.status_code == 404:
            raise FileNotFoundError(name)
        response.raise_for_status()
        return response.content.decode("utf-8")
    return (data_dir() / f"{name}.txt").read_text(encoding="utf-8")


def info() -> dict:
    """Where the files go and, in the cloud, as whom."""
    if backend() == "gcs":
        return {
            "backend": "gcs",
            "location": object_url("<name>").removesuffix("<name>.txt"),
            "identity": gcp.identity(),
        }
    return {
        "backend": "local",
        "location": str(data_dir()),
    }
