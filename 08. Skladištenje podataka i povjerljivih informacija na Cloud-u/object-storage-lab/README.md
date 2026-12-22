# praktikum-ssh-deploy

A tiny FastAPI app for weeks 7 and 8 of *Praktikum: Razvojne operacije*. It answers with the name of the user it belongs to and keeps short text files (`storage.py`): in a directory on the laptop, in the course's Cloud Storage bucket on the VM.

| Path | Answer |
|---|---|
| `/` | `{"user": "<APP_USER>", "message": "..."}` |
| `/health` | `{"status": "ok"}` |
| `/write/<name>?text=...` | writes `<name>.txt`, answers `{"name": "<name>", "bytes": N}` |
| `/read/<name>` | `{"name": "<name>", "content": "..."}`, or 404 |
| `/storage` | where the files go and, in the cloud, which service account the app uses |

## Run locally

```bash
docker compose up --build
curl http://localhost:8000/
curl "http://localhost:8000/write/hello?text=Pozdrav"
curl http://localhost:8000/read/hello
```

Or without Docker:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
python -m pytest -v
mkdir -p data
APP_USER=local DATA_DIR=data uvicorn main:app --reload
```

## On the course VM

Every push to `main` runs `.github/workflows/deploy.yml`, which connects to the VM over SSH and runs `sudo deploy-app`: it fetches `main` of this repository, builds the `Dockerfile` and starts the container. The app is then served at `https://<VM IP>.nip.io/<your username>/`.

The workflow never touches a secret. The app reads everything itself, as the VM's service account `praktikum-app`:

| Variable | Where from | Effect |
|---|---|---|
| `APP_MESSAGE` | `compose.yaml`: `app-message:1` (a reference, not the value) | the app reads that version of the secret from Secret Manager once and shows it on `/` |
| `GCS_BUCKET` | the VM (`/etc/deploy/deploy.conf`, not a secret) | the files become objects `<your username>/<name>.txt` in this bucket |

No key anywhere. `gcp.py` uses Application Default Credentials (`google.auth.default()`): on the VM they ask the metadata server for a short-lived token of `praktikum-app`, which may read `app-message` and read and write objects in the course bucket, nothing else. Locally there are no credentials: `/` answers 503 while `APP_MESSAGE` is set, and without `GCS_BUCKET` the files stay in `/data`. A new version of the message is a PR that changes `app-message:1` to `app-message:2`.
