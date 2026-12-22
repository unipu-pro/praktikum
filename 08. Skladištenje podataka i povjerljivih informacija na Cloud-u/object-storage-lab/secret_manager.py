"""Read a secret from Secret Manager, as the app itself (ADC, see gcp.py).

A secret is referenced as "<secret>:<version>", e.g. "app-message:1". The reference is
not secret, so it lives in compose.yaml and in git; the value never does. Pinning the
version makes a rotation visible: a PR that changes app-message:1 to app-message:2.

REST: GET https://secretmanager.googleapis.com/v1/projects/<project>/secrets/<secret>/versions/<version>:access
answers {"name": ..., "payload": {"data": "<base64 of the value>"}}.
The service account needs the role Secret Manager Secret Accessor on that secret.
"""
import base64

import gcp

SECRET_MANAGER_URL = "https://secretmanager.googleapis.com/v1"


def access(reference: str) -> str:
    """Return the value of "<secret>:<version>" ("<secret>" alone means latest)."""
    secret, _, version = reference.partition(":")
    url = f"{SECRET_MANAGER_URL}/projects/{gcp.project()}/secrets/{secret}/versions/{version or 'latest'}:access"
    response = gcp.http.get(url, headers=gcp.auth_headers())
    response.raise_for_status()
    return base64.b64decode(response.json()["payload"]["data"]).decode("utf-8")
