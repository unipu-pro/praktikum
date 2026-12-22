"""Who the app is on Google Cloud: Application Default Credentials (ADC).

secret_manager.py and storage.py call Google APIs over plain HTTPS with an OAuth 2.0
access token in the Authorization header. The token comes from ADC: google.auth.default()
looks for credentials in a fixed order, and on a GCP VM it finds the VM's metadata server
(http://metadata.google.internal), which hands out a one-hour token of the service account
attached to the VM (praktikum-app). No key anywhere: not in the code, not in an env file,
not on disk, not in GitHub.

On a laptop ADC would use `gcloud auth application-default login` instead; the tests
replace credentials() and project() with fake ones.
"""
import google.auth
import httpx
from google.auth.transport.requests import Request

# On the VM the scopes of the VM decide what the token may do ("Allow full access to all
# Cloud APIs" = cloud-platform); IAM roles of the service account decide the rest.
SCOPES = ["https://www.googleapis.com/auth/cloud-platform"]

# One HTTP client for the whole app. Tests swap it for one that never leaves the laptop.
http = httpx.Client(timeout=10)

_credentials = None   # found once by ADC; google-auth keeps the token inside
_project = None


def credentials():
    """Return valid credentials from ADC, with a fresh token."""
    global _credentials, _project
    if _credentials is None:
        _credentials, _project = google.auth.default(scopes=SCOPES)
    if not _credentials.valid:            # no token yet, or it expired (after one hour)
        _credentials.refresh(Request())
    return _credentials


def project() -> str:
    """Return the GCP project, found by ADC too (on the VM: the metadata server knows it)."""
    credentials()
    return _project


def auth_headers() -> dict:
    return {"Authorization": f"Bearer {credentials().token}"}


def identity() -> str:
    """The service account the app acts as (on the VM: praktikum-app@...)."""
    return getattr(credentials(), "service_account_email", "unknown")
