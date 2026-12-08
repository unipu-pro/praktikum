# Tjedan 7: SSH, SFTP i serviranje softvera

Termin: blok A, predavanje (80 min) + pauza + blok B, vježba na zajedničkom VM-u kolegija (80 min).

> **Ishod vježbe:** student se spaja na `praktikum-vm` ključem s passphraseom iz `ssh-agenta` (alias `praktikum-vm` u `~/.ssh/config`, otisak poslužitelja provjeren), prenosi datoteke sa `scp` i `sftp`, a u repozitoriju `unipu-pro/ssh-deploy-<korisnik>` spojen je PR s grane `feature/ssh-deploy` čiji workflow nakon spajanja SSH-om pokreće `sudo deploy-app` i isporučuje aplikaciju na `https://34.154.163.172.nip.io/<korisnik>/`. Kriteriji prihvaćanja su na vrhu [blok-b-vjezba.md](blok-b-vjezba.md).

| Datoteka | Sadržaj |
|---|---|
| [blok-a-predavanje.pptx](blok-a-predavanje.pptx) | Predavanje (80 min, 30 slajdova): SSH (port 22, ključevi, prijava potpisom, `known_hosts` i MITM, `~/.ssh/config`, passphrase i `ssh-agent`), SSH na GCP-u (metapodaci, OS Login, IAP, firewall), `scp`/`sftp`/`rsync`, korisnici, grupe, `chmod`, `sudo`, grupa `docker` = root, tajne na VM-u, tri modela CI ↔ VM (push preko SSH-a, slijepi pull, pull na webhook), Compose iza reverse proxyja, naša isporuka od PR-a do URL-a, most prema tjednu 8 (datoteke i tajne), provjera razumijevanja |
| [blok-b-vjezba.md](blok-b-vjezba.md) | Vježba (80 min): 1. dva para ključeva; 2. `~/.ssh/config`, `ssh-agent`, otisak i `known_hosts`; 3. `scp`, `sftp` i ovlasti; 4. repozitorij iz predloška, tajne, `deploy.yml`; 5. PR, datoteke kroz aplikaciju (`/write`, `/read`, `~/data`) i dva pitanja za razumijevanje |
| [praktikum-ssh-deploy-template/](praktikum-ssh-deploy-template/) | Sadržaj repozitorija-predloška `unipu-pro/praktikum-ssh-deploy-template`: FastAPI aplikacija (`main.py`, `storage.py` s datotekama u `/data`, u tjednu 8 object storage), testovi, `Dockerfile`, `compose.yaml` (lokalno i na VM-u, uz nastavnikov override) |
| [vm-setup/](vm-setup/) | Nastavnikova strana VM-a: `create-vm.sh`, `destroy-vm.sh`, `setup-vm.sh`, `deploy-app`, `git-askpass`, `compose.override.yaml`, `zz-praktikum.sudoers`, `praktikum-guard` (+ systemd timer), `instance_configs.cfg`, `proxy/` (Caddy), `add-ssh-keys.sh`, `check-student.sh` |
| `ssh-deploy-lab/` | Rješenje: stanje repozitorija nakon vježbe (`.github/workflows/deploy.yml`, nova poruka u `main.py`); skriveno lokalnim `.gitignore` |

## Raspored vježbe (80 min)
| Korak u [blok-b-vjezba.md](blok-b-vjezba.md) | Okvirno |
|---|---|
| 1. Dva para ključeva, slanje javnih ključeva | 10 min |
| 2. `~/.ssh/config`, `ssh-agent`, otisak i `known_hosts` | 15 min |
| 3. Datoteke na VM-u: `scp`, `sftp` i ovlasti | 15 min |
| 4. Isporuka iz GitHub Actionsa: predložak, tajne, workflow | 30 min |
| 5. PR, datoteke kroz aplikaciju, pitanja | 10 min |

## Priprema
- **Nastavnik (prije termina):** VM `praktikum-vm` napravljen i pripremljen skriptama iz `vm-setup/`, token organizacije upisan u `/etc/deploy/github-token`, repozitorij `unipu-pro/praktikum-ssh-deploy-template` objavljen i označen kao *Template repository*. Koraci su u `instructor-notes.md`.
- **Studenti:** `ssh -V` (OpenSSH na WSL-u ili macOS-u), `gh auth status` s opsegom `workflow`, Docker radi lokalno.

## Predaja (praktični zadatak 7)
Spojen PR iz `feature/ssh-deploy` u repozitoriju `ssh-deploy-<korisnik>`, s odgovorima na pitanja za razumijevanje u opisu PR-a; zeleni run `deploy` nakon spajanja (`test`, pa `deploy`) i aplikacija dostupna na `https://34.154.163.172.nip.io/<korisnik>/`.
