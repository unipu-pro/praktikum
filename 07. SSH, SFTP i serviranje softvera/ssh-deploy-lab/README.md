# praktikum-ssh-deploy

A tiny FastAPI app for week 7 of *Praktikum: Razvojne operacije*. It answers with the name of the user it belongs to and keeps short text files (`storage.py`: a directory now, object storage in week 8).

| Path | Answer |
|---|---|
| `/` | `{"user": "<APP_USER>", "message": "..."}` |
| `/health` | `{"status": "ok"}` |
| `/write/<name>?text=...` | writes `<name>.txt`, answers `{"name": "<name>", "bytes": N}` |
| `/read/<name>` | `{"name": "<name>", "content": "..."}`, or 404 |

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

Every push to `main` runs `.github/workflows/deploy.yml` (you write it in the lab). The workflow connects to the VM over SSH and runs `sudo deploy-app`, which fetches `main` of this repository, builds the `Dockerfile` and starts the container. The app is then served at `https://<VM IP>.nip.io/<your username>/`, and the files it writes are in `~/data` of your user on the VM.
