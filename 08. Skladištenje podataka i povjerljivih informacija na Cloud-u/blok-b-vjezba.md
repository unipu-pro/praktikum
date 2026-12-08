# Vježba (80 min): tajne i datoteke u oblaku, bez ijednog ključa

Prošli tjedan aplikacija je datoteke pisala u `/data` u kontejneru na VM-u, a poruka je bila u kodu. Danas aplikacija sama čita poruku iz **Secret Managera** i sprema datoteke kao objekte u **Cloud Storage**. Za oba servisa koristi isti identitet: service account `praktikum-app`, koji nastavnik dodijeli VM-u. Token tog računa aplikacija dobiva od **metadata servera** VM-a preko *Application Default Credentials* (ADC), primjera najbolje prakse iz predavanja. Ključa nema nigdje: ni u kodu, ni u env datoteci, ni u GitHubu. GitHub Actions i dalje samo pokreće `sudo deploy-app` i ne vidi nijednu tajnu.

```text
instructor (console):  IAM: you = Viewer          VM praktikum-vm runs as praktikum-app
                       app-message: praktikum-app = Secret Accessor
                       bucket <bucket>: praktikum-app = Storage Object User

push to main / Run workflow ──► sudo deploy-app ──► app-<korisnik> (compose.yaml: APP_MESSAGE=app-message:1,
                                                                    override: GCS_BUCKET=<bucket>)
app-<korisnik> ──google.auth.default()──► metadata server of the VM ──► token of praktikum-app (1 h)
      ├── GET  https://secretmanager.googleapis.com/v1/projects/<projekt>/secrets/app-message/versions/1:access
      └── PUT / GET https://storage.googleapis.com/<bucket>/<korisnik>/<name>.txt
```

> ### 🎯 Ishod vježbe
> Aplikacija na `https://34.154.163.172.nip.io/<korisnik>/` prikazuje poruku iz tajne `app-message` i sprema datoteke kao objekte `<korisnik>/<ime>.txt` u bucketu kolegija. Oboje radi kao service account VM-a `praktikum-app`, s tokenom s metadata servera; nigdje nema ključa ni vrijednosti tajne, a koju verziju tajne aplikacija čita piše u `compose.yaml`.
>
> **Kriteriji prihvaćanja:**
> 1. S VM-a ste `curl`-om dobili e-mail service accounta i token s metadata servera (korak 2), a `gcloud secrets versions access 1 --secret app-message` na laptopu vam vraća `PERMISSION_DENIED`.
> 2. Spojen PR s grane `feature/message-from-secret` (`gcp.py`, `secret_manager.py`, `main.py`, `compose.yaml` s `APP_MESSAGE: app-message:1`, testovi): `/` nakon isporuke pokazuje poruku iz verzije 1.
> 3. Spojen PR s grane `feature/object-storage` s gotovim `storage.py` i `tests/test_storage.py`; svi testovi prolaze lokalno i u jobu `test` bez mreže i GCP računa.
> 4. `https://34.154.163.172.nip.io/<korisnik>/storage` pokazuje `"backend": "gcs"` i `"identity": "praktikum-app@..."`, a objekt `<korisnik>/hello.txt` stvoren preko `/write/hello` vidi se u konzoli (Cloud Storage → bucket → mapa `<korisnik>`).
> 5. Nakon koraka 6 `/` pokazuje poruku iz verzije 2: jedan ručni run (*Run workflow*) i spojen PR `feature/message-v2` koji mijenja samo `app-message:1` u `app-message:2`.
> 6. Vrijednost tajne i token nisu u vašem repozitoriju ni u logu runa.
> 7. Poruke commitova i naslovi PR-ova slijede Conventional Commits; u opisu PR-a `feature/object-storage` su odgovori na tri pitanja za razumijevanje.
>
> **Predaja:** tri spojena PR-a u repozitoriju `ssh-deploy-<korisnik>` (`feature/message-from-secret`, `feature/object-storage`, `feature/message-v2`), s odgovorima na pitanja u opisu drugog.

| Korak | Tko | Okvirno |
|---|---|---|
| 1. Pristup GCP projektu | nastavnik u konzoli, vi `gcloud` | 10 min |
| 2. Identitet VM-a i metadata server | nastavnik u konzoli, vi na VM-u | 10 min |
| 3. Tajna `app-message` | nastavnik u konzoli | 5 min |
| 4. Poruka iz tajne: PR 1 | vi | 25 min |
| 5. Datoteke u Cloud Storageu: PR 2 | vi | 20 min |
| 6. Nova verzija poruke | nastavnik, pa vi | 10 min |

**Oznake u uputama:** `<korisnik>` je vaš GitHub login malim slovima, isto kao vaš korisnik na VM-u (tjedan 7). `<projekt>` i `<bucket>` nastavnik piše na ploču. Radite na laptopu (WSL ili macOS), u svom repozitoriju `ssh-deploy-<korisnik>` iz tjedna 7.

---

## 1. Pristup GCP projektu

Pratite na projektoru: nastavnik u konzoli (**IAM & Admin → IAM → Grant access**) svakog od vas dodaje kao zaseban **principal**, vaš Google račun (`user:<vaš e-mail>`), s ulogom **Viewer**: gledate gotovo sve u projektu, ništa ne mijenjate. Vidite imena tajni i njihove verzije, ali ne i vrijednosti; vrijednost smije čitati samo aplikacija.

To je uvod u grupni projekt, u kojem ćete imati vlastiti projekt. Kad nastavnik završi (prava se šire nekoliko minuta):

1. Otvorite <https://console.cloud.google.com>, gore lijevo izaberite projekt `<projekt>`.
2. **IAM & Admin → IAM**: pronađite sebe i svoju ulogu.
3. **IAM & Admin → Service Accounts**: `praktikum-app`, budući identitet vaših aplikacija. Kartica **Keys** je prazna i takva ostaje.
4. **Cloud Storage → Buckets → `<bucket>`**: zasad je prazan. Kartica **Permissions**: `praktikum-app` ima ulogu *Storage Object User* samo na ovom bucketu.

Zatim instalirajte (<https://cloud.google.com/sdk/docs/install>) i prijavite se koristeći `gcloud` na laptopu istim Google računom:

```bash
gcloud auth login
gcloud config set project <projekt>
gcloud secrets list           # empty for now: no secrets yet
```

---

## 2. Identitet VM-a i metadata server

Aplikacija na VM-u treba identitet na GCP-u. Umjesto ključa service accounta, koji bi trebalo negdje spremiti, čuvati i rotirati, nastavnik service account **dodijeli samom VM-u**. Pratite na projektoru:

1. **Compute Engine → VM instances → `praktikum-vm` → Stop** (service account se mijenja samo na zaustavljenom VM-u; vaše aplikacije nakratko ne rade).
2. **Edit → Security and access → Identity and API access**:
   - *Service account*: `praktikum-app`
   - *Access scopes*: **Allow full access to all Cloud APIs** (što token smije, odlučuju IAM uloge, ne scope)
3. **Save → Start**. Statička IP adresa ostaje ista, a kontejneri se sami ponovno pokrenu (`restart: unless-stopped`).

Svaki GCP VM ima **metadata server** na adresi `http://metadata.google.internal` (169.254.169.254), dostupnoj samo iznutra. On zna kojem projektu VM pripada i kao koji service account radi, i izdaje mu tokene koji vrijede sat vremena. Pogledajte s VM-a:

```bash
ssh praktikum-vm
curl -s -H "Metadata-Flavor: Google" \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/email
curl -s -H "Metadata-Flavor: Google" \
    http://metadata.google.internal/computeMetadata/v1/project/project-id
curl -s -H "Metadata-Flavor: Google" \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token | head -c 60; echo
curl -s http://metadata.google.internal/computeMetadata/v1/project/project-id    # without the header: 403
exit
```

Zaglavlje `Metadata-Flavor: Google` štiti od toga da preglednik ili preusmjeravanje slučajno pošalju zahtjev metadata serveru. Biblioteka `google-auth` radi isto što i `curl` iznad: `google.auth.default()` (ADC) traži vjerodajnice redom (varijabla `GOOGLE_APPLICATION_CREDENTIALS`, `gcloud auth application-default login`, metadata server) i na VM-u pronađe metadata server. Isti kod bi na laptopu radio s vašim računom, a u Cloud Runu s identitetom servisa.

---

## 3. Tajna `app-message` (nastavnik)

Pratite na projektoru: **Security → Secret Manager → Create secret**:
- *Name*: `app-message`
- *Secret value*: npr. `Pozdrav iz Secret Managera (verzija 1)`
- *Replication policy*: **Manually manage locations** → `europe-west8` (tajna ne napušta EU)

Tajna je ime s pravima, a vrijednosti su numerirane **verzije**; ovo je verzija 1. Zatim u tajni **Permissions → Grant access**: principal `praktikum-app@<projekt>.iam.gserviceaccount.com`, uloga **Secret Manager Secret Accessor**. Pravo je samo na ovoj tajni, ne na cijelom projektu.

Provjerite s laptopa:

```bash
gcloud secrets list
gcloud secrets versions list app-message
gcloud secrets versions access 1 --secret app-message     # PERMISSION_DENIED: you are only a Viewer
```

Vi tajnu vidite, ali je ne možete pročitati. Može je samo aplikacija, kao `praktikum-app`.

---

## 4. Poruka iz tajne: PR 1

Aplikacija dosad poruku ima u kodu (`MESSAGE` u `main.py`). Neka je čita iz Secret Managera, a konstanta neka ostane zadana vrijednost dok tajna nije zadana. Kod je gotov; kopirajte ga i pročitajte.

```bash
cd ssh-deploy-<korisnik>
git checkout main && git pull
git checkout -b feature/message-from-secret
```

### 4.1 Ovisnosti
`httpx` je dosad bio samo za testove; sada ga koristi i aplikacija. `google-auth` provodi ADC i osvježava token.

```text
# requirements.txt
fastapi==0.165.0
uvicorn==0.55.0
httpx==0.29.0
google-auth[requests]==2.63.3
```

```text
# requirements-dev.txt
-r requirements.txt
pytest==9.2.0
```

U `Dockerfile` zamijenite `COPY main.py storage.py ./` s `COPY *.py ./`, jer aplikacija sada ima više modula.

### 4.2 `gcp.py`: tko je aplikacija na GCP-u
Nova datoteka. Jedno mjesto za vjerodajnice, projekt i HTTP klijent; koriste ga i tajne i (u koraku 5) Cloud Storage.

```python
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
```

### 4.3 `secret_manager.py`: čitanje jedne verzije tajne
Secret Manager je također web servis: `GET` na `…/versions/<verzija>:access` vraća JSON u kojem je vrijednost zapisana kao base64.

```python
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
```

### 4.4 `main.py` i `compose.yaml`
U `main.py` dodajte uvoze `functools` i `secret_manager`, a funkciju `index` zamijenite funkcijama `message` i `index`:

```python
import functools
import os
...
import secret_manager
import storage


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
```

U `compose.yaml` ide **referenca** na tajnu, ime i verzija. Ona nije tajna, pa smije u git; vrijednost nikad. Pravilo kolegija: svaka tajna u Secret Manageru koju koristi aplikacija ima prefiks `app-`, a varijabla okoline s referencom isto ime velikim slovima s `APP_` (`app-message` → `APP_MESSAGE`):

```yaml
    environment:
      APP_USER: ${APP_USER:-local}
      APP_MESSAGE: app-message:1              # <secret>:<version> in Secret Manager, not the value
```

Fiksna verzija (`:1`), a ne `latest`, znači da se poruka mijenja samo promjenom `compose.yaml`, dakle PR-om koji se vidi u povijesti (korak 6).

### 4.5 Testovi bez oblaka
`tests/conftest.py` (novo): svaki test kreće bez postavki oblaka iz okoline laptopa.

```python
"""Every test starts without cloud settings from the laptop's environment."""
import pytest

import main


@pytest.fixture(autouse=True)
def clean_environment(monkeypatch):
    for name in ("APP_MESSAGE", "GCS_BUCKET"):
        monkeypatch.delenv(name, raising=False)
    main.message.cache_clear()
    yield
    main.message.cache_clear()
```

`tests/test_secret_manager.py` (novo): lažni Secret Manager u memoriji (`httpx.MockTransport`), lažne vjerodajnice i projekt.

```python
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
```

Ako u `tests/test_main.py` imate test koji postavlja varijablu `MESSAGE`, obrišite ga; poruka sada dolazi iz tajne.

```bash
python -m pytest -v
docker compose up --build    # locally / answers 503: no credentials in the container (that is fine)
```

### 4.6 PR i isporuka
```bash
git add requirements.txt requirements-dev.txt Dockerfile gcp.py secret_manager.py main.py compose.yaml tests/
git commit -m "<type>: read the message from Secret Manager"
git push -u origin feature/message-from-secret
gh pr create --base main --title "<type>: read the message from Secret Manager" --body "The app reads app-message:1 itself, with Application Default Credentials (service account of the VM). No key, no value in the repository."
gh pr checks --watch
gh pr merge --merge --delete-branch
gh run watch
```

`<type>` izaberite sami prema <https://www.conventionalcommits.org/en/v1.0.0/#summary>: aplikacija dobiva novu mogućnost, a verzija treba porasti za **minor**.

Otvorite `https://34.154.163.172.nip.io/<korisnik>/`: poruka je ona iz tajne. Workflow se nije promijenio; on samo pokreće `sudo deploy-app` i tajnu nikad ne vidi.

---

## 5. Datoteke u Cloud Storageu: PR 2

Cloud Storage je web servis: objekt se piše s `PUT`, a čita s `GET` na `https://storage.googleapis.com/<bucket>/<objekt>`, s istim tokenom kao Secret Manager. Ime bucketa nije tajna; na VM-u ga postavlja nastavnikov override (`GCS_BUCKET`), a lokalno ga nema, pa datoteke ostaju u `/data`.

```bash
git checkout main && git pull
git checkout -b feature/object-storage
```

### 5.1 `storage.py`
Zamijenite cijeli `storage.py`:

```python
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
```

Usporedite `write_text` i `read_text` s tjednom 7: grana `gcs` šalje `PUT` i `GET` na istu adresu. Odgovor `404` znači da objekt ne postoji i postaje `FileNotFoundError`, koji `main.py` već pretvara u HTTP `404`, isto kao lokalno; svaka druga greška (`401`, `403`, `5xx`) postaje iznimka preko `raise_for_status()`. Mapa `<korisnik>/` u bucketu ne postoji zasebno: ona je samo dio imena objekta.

### 5.2 Endpoint `/storage`
U `main.py` dodajte endpoint koji pokazuje gdje idu datoteke i kao tko:

```python
@app.get("/storage")
def storage_info() -> dict:
    """Where the files go: a directory, or a bucket and the service account of the VM."""
    return storage.info()
```

### 5.3 Testovi
`tests/test_storage.py` (novo): lažni Cloud Storage u memoriji i lažne vjerodajnice.

```python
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
```

```bash
python -m pytest -v          # all tests pass
```

### 5.4 PR i isporuka
```bash
git add storage.py main.py tests/test_storage.py
git commit -m "<type>: store files in Cloud Storage"
git push -u origin feature/object-storage
gh pr create --base main --title "<type>: store files in Cloud Storage" --body "With GCS_BUCKET (set on the VM) files are objects <user>/<name>.txt in the course bucket, written as the VM's service account."
gh pr checks --watch
gh pr merge --merge --delete-branch
gh run watch
```

Provjerite u pregledniku:

| Adresa | Očekivano |
|---|---|
| `https://34.154.163.172.nip.io/<korisnik>/storage` | `"backend": "gcs"`, `"identity": "praktikum-app@<projekt>.iam.gserviceaccount.com"` |
| `/<korisnik>/write/hello?text=Pozdrav iz aplikacije` | `{"name": "hello", "bytes": 21}` |
| `/<korisnik>/read/hello` | tekst iz bucketa |

U konzoli: **Cloud Storage → Buckets → `<bucket>` → `<korisnik>/` → `hello.txt`**. Otvorite objekt i pogledajte sadržaj, veličinu i vrijeme. Vidite i mape kolega: svi pišete kao isti `praktikum-app`, pa je prefiks `<korisnik>/` samo dogovor (pitanje 1).

---

## 6. Nova verzija poruke

Pratite na projektoru. Nastavnik u tajni `app-message` doda **New version**, npr. `Pozdrav iz Secret Managera (verzija 2)`.

Vi prvo ručno pokrenite isporuku, bez ikakve promjene koda (*Actions → deploy → Run workflow*, ili):

```bash
gh workflow run deploy.yml --ref main
gh run watch
```

Stranica i dalje pokazuje verziju 1: `compose.yaml` traži `app-message:1`. Zatim promijenite referencu:

```bash
git checkout main && git pull
git checkout -b feature/message-v2
# compose.yaml: APP_MESSAGE: app-message:2
git commit -am "<type>: show version 2 of app-message"
git push -u origin feature/message-v2
gh pr create --base main --title "<type>: show version 2 of app-message" --body "Rotation: app-message:1 -> app-message:2."
gh pr checks --watch
gh pr merge --merge --delete-branch
gh run watch
```

Sada `/` pokazuje verziju 2. Promjena varijable u `compose.yaml` ponovno stvara kontejner, a nova aplikacija pročita novu verziju. Nakon što svi provjere svoje stranice, nastavnik u konzoli verziju 1 postavi na *Disable*. Rotacija je tako vidljiva u povijesti repozitorija, a ključa koji bi trebalo rotirati nema: tokene metadata servera Google sam mijenja svakih sat vremena.

---

## Pitanja za razumijevanje (odgovore dodajte u opis PR-a `feature/object-storage`: `gh pr edit <broj> --body-file -`)

1. Svi pišete u bucket kao `praktikum-app`. Može li aplikacija kolege prepisati vašu datoteku `hello.txt`? Što bi trebalo promijeniti da ne može?
2. U koraku 2 ste s VM-a `curl`-om dobili token `praktikum-app`. Što s njim može svaki korisnik VM-a? Zašto je to ovdje prihvatljivo, a u grupnom projektu (svaka grupa svoje tajne, isti VM) nije?
3. Usporedite s ključem service accounta spremljenim kao tajna: što sve otpada (stvaranje, spremanje, rotacija, curenje)? Zašto u `compose.yaml` pišemo `app-message:1`, a ne `latest`?

---

## Česti problemi

| Poruka | Uzrok i rješenje |
|---|---|
| `curl` na metadata server vraća `Missing Metadata-Flavor:Google header` | Zaboravili ste `-H "Metadata-Flavor: Google"` |
| `curl` za `…/service-accounts/default/email` vraća `…-compute@developer.gserviceaccount.com` | Nastavnik još nije promijenio service account VM-a (korak 2) |
| `gcloud`: `PERMISSION_DENIED` za `secretmanager.versions.access` | Tako i treba: vi ste Viewer, tajnu čita samo aplikacija |
| `/` vraća `503`, `cannot read secret …: … DefaultCredentialsError` | Lokalno u Dockeru nema vjerodajnica; to je očekivano. Na VM-u: VM još nema service account (korak 2) |
| `/` vraća `503`, `… 403 Forbidden` za `secretmanager.googleapis.com` | `praktikum-app` nema *Secret Accessor* na tajni (korak 3), ili VM ima ograničene *Access scopes* (korak 2) |
| `/` vraća `503`, `… 404 Not Found` | Pogrešno ime ili verzija u `APP_MESSAGE`, ili verzija ne postoji (još) |
| `/` nakon dodavanja verzije 2 i dalje pokazuje staru poruku | Tako i treba dok je u `compose.yaml` `app-message:1`; aplikacija tajnu pročita jednom i čuva je do ponovnog pokretanja |
| `/storage`: `"backend": "local"` na VM-u | Na VM-u nije postavljen `GCS_BUCKET`: nastavnik treba pokrenuti `update-vm.sh <bucket>` |
| `/write/...`: `500`, u logu `403 Forbidden` za `storage.googleapis.com` | `praktikum-app` nema prava na bucket ili VM ima ograničene *Access scopes* (pitajte nastavnika) |
| `ModuleNotFoundError: No module named 'gcp'` u kontejneru | U `Dockerfile` je ostalo `COPY main.py storage.py ./`: zamijenite s `COPY *.py ./` |
