# Tjedan 8: Skladištenje podataka i povjerljivih informacija na Cloud-u

Termin: blok A, predavanje (80 min) + pauza + blok B, vježba na zajedničkom VM-u kolegija i u GCP projektu kolegija (80 min).

> **Ishod vježbe:** aplikacija na `https://34.154.163.172.nip.io/<korisnik>/` prikazuje poruku iz tajne `app-message` i sprema datoteke kao objekte `<korisnik>/<ime>.txt` u bucketu kolegija (Cloud Storage, `PUT` i `GET` preko REST API-ja). Oboje čita sama aplikacija, kao service account VM-a `praktikum-app`, s tokenom s metadata servera (Application Default Credentials). Ključa nema nigdje; u `compose.yaml` je samo referenca `app-message:1`, a workflow `deploy` i dalje samo pokreće `sudo deploy-app`. Kriteriji prihvaćanja su na vrhu [blok-b-vjezba.md](blok-b-vjezba.md).

| Datoteka | Sadržaj |
|---|---|
| [blok-a-predavanje.pptx](blok-a-predavanje.pptx) | Predavanje (80 min, 28 slajdova): block, file i object storage i baze; Cloud Storage (bucketi, objekti, klase, lifecycle, uniform access, public access prevention, signed URL, REST API); IAM, service accounti, metadata server, ADC, ključevi, Workload Identity Federation i IAM uvjeti; tajne (gdje ne smiju biti, od `.env` do Secret Managera, verzije, rotacija, aplikacija čita tajnu); šest koraka vježbe; provjera razumijevanja |
| [blok-b-vjezba.md](blok-b-vjezba.md) | Vježba (80 min, 6 koraka): 1. pristup projektu (Viewer); 2. service account `praktikum-app` na VM-u, metadata server; 3. tajna `app-message`; 4. aplikacija čita tajnu (PR 1); 5. gotov `storage.py` piše u Cloud Storage (PR 2); 6. verzija 2 poruke (PR 3) |
| [gcp-setup/](gcp-setup/) | Nastavnikova strana: `setup-gcp.sh` (API-ji, bucket, SA `praktikum-app` s pravom na bucket) i `vm/` (`update-vm.sh <bucket>`, `deploy-app` i `compose.override.yaml` s `GCS_BUCKET`). Studente, service account VM-a i tajnu nastavnik postavlja u konzoli na vježbi |
| `object-storage-lab/` | Rješenje: stanje repozitorija `ssh-deploy-<korisnik>` nakon PR-ova 1 i 2; skriveno lokalnim `.gitignore` |

## Raspored vježbe (80 min)
| Korak u [blok-b-vjezba.md](blok-b-vjezba.md) | Tko | Okvirno |
|---|---|---|
| 1. Pristup GCP projektu | nastavnik u konzoli, studenti `gcloud` | 10 min |
| 2. Identitet VM-a i metadata server | nastavnik u konzoli, studenti na VM-u | 10 min |
| 3. Tajna `app-message` | nastavnik u konzoli | 5 min |
| 4. Poruka iz tajne: PR 1 | studenti | 25 min |
| 5. Datoteke u Cloud Storageu: PR 2 | studenti | 20 min |
| 6. Nova verzija poruke | nastavnik, pa studenti | 10 min |

## Priprema
- **Nastavnik (prije termina):** `gcp-setup/setup-gcp.sh` (bucket, SA `praktikum-app`; kopira `vm/` na VM i pokreće `update-vm.sh <bucket>`). Na ploču: `<projekt>`, `<bucket>`. Koraci su u `instructor-notes.md`.
- **Studenti:** repozitorij `ssh-deploy-<korisnik>` iz tjedna 7 sa zelenim workflowom `deploy`, `ssh praktikum-vm` radi, Google račun (adresu poslati nastavniku prije termina), instaliran `gcloud` CLI (<https://cloud.google.com/sdk/docs/install>).

## Predaja (praktični zadatak 8)
Tri spojena PR-a u repozitoriju `ssh-deploy-<korisnik>`: `feature/message-from-secret`, `feature/object-storage` (s odgovorima na tri pitanja za razumijevanje u opisu) i `feature/message-v2`. Nakon zadnje isporuke `https://34.154.163.172.nip.io/<korisnik>/storage` pokazuje `"backend": "gcs"`, a `/` poruku iz verzije 2 tajne `app-message`.
