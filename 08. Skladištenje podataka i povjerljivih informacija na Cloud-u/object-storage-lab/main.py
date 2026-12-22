"""praktikum-ssh-deploy: a tiny web app that says whose app it is and keeps text files.

On the course VM the variable APP_USER is set by the instructor's deploy script
(it is the Linux user that ran `sudo deploy-app`). Locally it comes from compose.yaml.
Both file endpoints are GET, so they work straight from the browser's address bar.
"""

import functools
import os
from typing import Annotated

from fastapi import FastAPI, HTTPException, Path, Query

import secret_manager
import storage

# The default text, used while APP_MESSAGE is not set.
MESSAGE = "Deployed over SSH by GitHub Actions!"

app = FastAPI(title="praktikum-ssh-deploy")

# A file name is lowercase letters, digits and dashes: no "/" or "..", so nobody can
# write outside the data directory. FastAPI answers 422 for any other name.
FileName = Annotated[str, Path(pattern=r"^[a-z0-9][a-z0-9-]{0,63}$")]


def app_user() -> str:
    """Return the owner of this deployment, read from the environment."""
    return os.environ.get("APP_USER", "unknown")


@functools.cache
def message() -> str:
    """The text on /. With APP_MESSAGE=<secret>:<version> (compose.yaml) the app reads it
    from Secret Manager once, as its own service account, and keeps it until it restarts."""
    reference = os.environ.get("APP_MESSAGE")
    if not reference:
        return MESSAGE
    return secret_manager.access(reference)


@app.get("/")
def index() -> dict:
    try:
        text = message()
    except Exception as error:      # no credentials, no permission, no such secret...
        raise HTTPException(
            status_code=503,
            detail=f"cannot read secret {os.environ.get('APP_MESSAGE')}: {error}",
        )
    return {
        "user": app_user(),
        "message": text,
    }


@app.get("/health")
def health() -> dict:
    return {
        "status": "ok",
    }


@app.get("/storage")
def storage_info() -> dict:
    """Where the files go: a directory, or a bucket and the service account of the VM."""
    return storage.info()


@app.get("/write/{name}")
def write_file(name: FileName, text: Annotated[str, Query(max_length=1000)]) -> dict:
    """Write ?text=... to the file <name>.txt. The query string ends up in access logs,
    so it is fine for notes but never for a secret."""
    return {
        "name": name,
        "bytes": storage.write_text(name, text),
    }


@app.get("/read/{name}")
def read_file(name: FileName) -> dict:
    """Return the content of the file <name>.txt."""
    try:
        content = storage.read_text(name)
    except FileNotFoundError:
        raise HTTPException(status_code=404, detail=f"file {name} does not exist")
    return {
        "name": name,
        "content": content,
    }
