# Vježba (80 min): SSH, SFTP i isporuka na VM

Danas prvi put radimo na pravom poslužitelju u oblaku: jednom zajedničkom VM-u kolegija na GCP-u (`praktikum-vm`). Na njega se spajamo SSH-om, prenosimo datoteke i na kraju ga GitHub Actions sam ažurira kad spojimo PR.

```text
your laptop ──ssh / sftp──►  praktikum-vm  ◄──ssh: sudo deploy-app──  GitHub Actions
                              │
                              ├─ /home/<korisnik>        your home, nobody else can read it
                              └─ Caddy :443 ──► app-<korisnik>:8000  https://34.154.163.172.nip.io/<korisnik>/
```

> ### 🎯 Ishod vježbe
> Spajate se na `praktikum-vm` naredbom `ssh praktikum-vm`, ključem s lozinkom (passphrase) iz `ssh-agenta`, nakon što ste provjerili otisak (fingerprint) poslužitelja. U repozitoriju `unipu-pro/ssh-deploy-<korisnik>` spojen je PR s grane `feature/ssh-deploy` koji dodaje `.github/workflows/deploy.yml`, a nakon spajanja `https://34.154.163.172.nip.io/<korisnik>/` prikazuje vaše ime i vašu novu poruku.
>
> **Kriteriji prihvaćanja:**
> 1. Imate **dva** para ključeva ed25519: osobni `~/.ssh/praktikum_ed25519` **s** passphraseom i CI ključ `~/.ssh/praktikum_ci_ed25519` **bez** njega; nastavniku ste poslali samo dvije `.pub` datoteke.
> 2. `~/.ssh/config` ima `Host praktikum-vm`, a `ssh praktikum-vm` radi bez upisivanja IP-a, korisnika i passphrasea (ključ je u agentu). Otisak koji ste potvrdili s `yes` jednak je otisku koji je pokazao nastavnik.
> 3. Na VM-u u `~` postoje `from-vm.txt` (napravljen na VM-u) i `from-laptop.txt` (poslan sa `scp`) te `from-sftp.txt` (poslan sa `sftp`); `ls /home/<kolega>` završava s `Permission denied`.
> 4. Repozitorij `ssh-deploy-<korisnik>` napravljen je iz predloška `unipu-pro/praktikum-ssh-deploy-template`, ima tajnu `SSH_PRIVATE_KEY` te varijable `VM_HOST`, `VM_USER` i `VM_FINGERPRINT`. Workflow se na VM spaja akcijom `appleboy/ssh-action` **s provjerom otiska** (`fingerprint`).
> 5. Run workflowa `deploy` nakon spajanja PR-a je zelen (`test`, pa `deploy`), a sažetak runa vodi na `https://34.154.163.172.nip.io/<korisnik>/` s porukom iz PR-a.
> 6. U pregledniku ste aplikacijom zapisali i pročitali datoteku (`/<korisnik>/write/hello?text=...`, pa `/<korisnik>/read/hello`), a `~/data/hello.txt` na VM-u ste pročitali i preko `ssh`a ili `sftp`a.
> 7. Poruke commitova i naslov PR-a slijede Conventional Commits; u opisu PR-a su odgovori na dva pitanja za razumijevanje.
>
> **Predaja:** spojen PR iz `feature/ssh-deploy` u repozitoriju `ssh-deploy-<korisnik>`, s odgovorima na pitanja u opisu PR-a.

| Sadržaj | Okvirno |
|---|---|
| 1. Dva para ključeva, slanje javnih ključeva | 10 min |
| 2. `~/.ssh/config`, `ssh-agent`, otisak i `known_hosts` | 15 min |
| 3. Datoteke na VM-u: `scp`, `sftp` i ovlasti | 15 min |
| 4. Isporuka iz GitHub Actionsa: predložak, tajne, workflow | 30 min |
| 5. PR, datoteke kroz aplikaciju, pitanja | 10 min |

**Oznake u uputama:** `<korisnik>` je vaš GitHub login **malim slovima** (`gh api user -q .login | tr A-Z a-z`); isto ime dobiva i vaš korisnik na VM-u. Javna (statična) adresa VM-a je `34.154.163.172`. Za web koristimo ime `34.154.163.172.nip.io`: besplatni DNS servis nip.io svako takvo ime razrješava na IP adresu iz imena, a uz ime Caddy na VM-u sam dobije HTTPS certifikat od Let's Encrypta.

---

## 1. Dva para ključeva

SSH ključ je **par**: privatni ključ ostaje kod vas (nikad ga ne šaljete, ne commitate, ne kopirate u chat), a javni (`.pub`) smijete dati svakome. Poslužitelj s vašim javnim ključem može provjeriti da ste vi vi, ali iz njega ne može izračunati privatni.

Trebaju nam dva para:

| Ključ | Tko ga koristi | Passphrase | Zašto |
|---|---|---|---|
| `praktikum_ed25519` | vi, s laptopa | **da** | ako netko ukrade datoteku, bez passphrasea je beskorisna |
| `praktikum_ci_ed25519` | GitHub Actions | **ne** | runner nema koga pitati za lozinku; zato je zaseban i lako ga je opozvati |

```bash
login=$(gh api user -q .login | tr '[:upper:]' '[:lower:]')
echo "$login"

# 1) personal key, WITH a passphrase (type it twice; it is not shown)
ssh-keygen -t ed25519 -C "$login" -f ~/.ssh/praktikum_ed25519

# 2) CI key, WITHOUT a passphrase (-N "")
ssh-keygen -t ed25519 -C "$login" -N "" -f ~/.ssh/praktikum_ci_ed25519

ls -l ~/.ssh/praktikum*
cat ~/.ssh/praktikum_ed25519.pub ~/.ssh/praktikum_ci_ed25519.pub
```

- `-C "$login"` je komentar na kraju javnog ključa. GCP konzola iz njega čita **ime korisnika** na VM-u, zato mora biti točno vaš login malim slovima.
- Pogledajte ovlasti: privatni ključ je `-rw-------` (600, čita ga samo vlasnik), javni `-rw-r--r--` (644). Ako je privatni ključ čitljiv drugima, `ssh` ga odbije koristiti.

**Pošaljite nastavniku obje linije koje je ispisao `cat`** (kanal kolegija). Počinju sa `ssh-ed25519 AAAA...` i završavaju vašim loginom. Datoteke bez `.pub` ne šaljete nikome.

Nastavnik uživo u GCP konzoli (*Compute Engine → VM instances → praktikum-vm → Edit → SSH Keys → Add item*) dodaje vaše ključeve. Google guest agent na VM-u za svaki novi ključ napravi Linux korisnika `<korisnik>` i upiše ključ u njegov `~/.ssh/authorized_keys`. Kasnije u semestru (tjedan 9) isto radimo Terraformom.

---

## 2. `~/.ssh/config`, `ssh-agent` i otisak poslužitelja

### 2.1 Prvo spajanje i otisak (fingerprint)

```bash
ssh -i ~/.ssh/praktikum_ed25519 "$login"@34.154.163.172
```
Prvi put `ssh` ne zna tko je na toj adresi i pita:
```text
The authenticity of host '34.154.163.172 (34.154.163.172)' can't be established.
ED25519 key fingerprint is SHA256:Xb3k...
Are you sure you want to continue connecting (yes/no/[fingerprint])?
```
**Ne upisujte odmah `yes`.** Usporedite `SHA256:...` s otiskom koji nastavnik pokazuje na projektoru (ispisan na samom VM-u naredbom `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`). Ako su isti, razgovarate s pravim poslužiteljem: upišite `yes`. Ako nisu, netko između vas i VM-a se predstavlja kao VM (*man-in-the-middle*): upišite `no` i javite nastavniku.

Zatim upišite passphrase osobnog ključa. Na VM-u:
```bash
whoami
hostname
exit
```

### 2.2 `known_hosts`
`yes` je spremio javni ključ poslužitelja u `~/.ssh/known_hosts`. Od sada `ssh` pri svakom spajanju provjerava da je ključ isti, i bez pitanja prekida vezu ako nije.
```bash
ssh-keygen -F 34.154.163.172                          # the line for the VM (it may be hashed: |1|...)
ssh-keygen -lF 34.154.163.172                         # the same line as a fingerprint: SHA256:Xb3k...
```
Ovu liniju u koraku 4 dajemo GitHub Actionsu, da i runner zna s kim smije razgovarati.

### 2.3 `~/.ssh/config`
Umjesto `-i`, korisnika i IP-a u svakoj naredbi, napišemo ih jednom. Dodati na kraj `~/.ssh/config` (napraviti datoteku ako ne postoji):
```text
Host praktikum-vm
    HostName 34.154.163.172
    User <korisnik>
    IdentityFile ~/.ssh/praktikum_ed25519
    IdentitiesOnly yes
    AddKeysToAgent yes
```
```bash
chmod 600 ~/.ssh/config
ssh praktikum-vm                            # asks for the passphrase once more
```
- `IdentitiesOnly yes`: ponudi samo ovaj ključ (inače `ssh` proba sve ključeve iz agenta i poslužitelj može prekinuti nakon previše pokušaja).
- `AddKeysToAgent yes`: nakon prvog upisa passphrasea ključ ostaje u agentu.
- Na macOS-u dodajte i `UseKeychain yes`, pa passphrase pamti Keychain.

### 2.4 `ssh-agent`
Agent je mali proces koji drži **otključan** ključ u memoriji, pa passphrase upisujete jednom po prijavi, a ne pri svakom spajanju.
```bash
ssh-add -l                                  # which keys does the agent hold?
# "Could not open a connection to your authentication agent" (WSL): start one in this shell
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/praktikum_ed25519            # passphrase, once
ssh-add -l                                  # 256 SHA256:... <korisnik> (ED25519)
ssh praktikum-vm                            # no passphrase now
```
Agent nikad ne daje privatni ključ van: samo potpisuje izazov poslužitelja u vaše ime.

---

## 3. Datoteke na VM-u: `scp`, `sftp` i ovlasti

### 3.1 Datoteka napravljena na VM-u
```bash
ssh praktikum-vm
id                                          # uid, gid and groups: no sudo, no docker
pwd                                         # /home/<korisnik>
ls -ld ~                                    # drwx------: only you
echo "written on $(hostname) at $(date -Iseconds)" > ~/from-vm.txt
cat ~/from-vm.txt
exit
```

### 3.2 Datoteka s laptopa: `scp`
`scp` kopira datoteke **preko iste SSH veze** (isti ključ, isti `~/.ssh/config`, isti port 22).
```bash
echo "written on my laptop by $USER" > from-laptop.txt
scp from-laptop.txt praktikum-vm:~/         # laptop -> VM
scp praktikum-vm:~/from-vm.txt .            # VM -> laptop
cat from-vm.txt
```

### 3.3 Interaktivno: `sftp`
`sftp` je "FTP preko SSH-a": naredbe kao u ljusci, ali s dvije strane (lokalno je `l`-naredba: `lls`, `lcd`).
```bash
echo "sent with sftp" > from-sftp.txt
sftp praktikum-vm
```
```text
sftp> pwd
sftp> ls -l
sftp> put from-sftp.txt
sftp> lls
sftp> get from-vm.txt from-vm-again.txt
sftp> bye
```
Isto sučelje imaju i grafički klijenti (FileZilla, Cyberduck, VS Code Remote-SSH): svi koriste SSH.

### 3.4 Što ne smijete (i zašto)
```bash
ssh praktikum-vm
ls /home                                    # everybody's home directories
ls /home/<kolega>                           # Permission denied: drwx------ of somebody else
cat /etc/deploy/github-token                # Permission denied: root:root 600
docker ps                                   # permission denied on /var/run/docker.sock
sudo -l                                     # the only thing you may run as root
ls -l /usr/local/bin/deploy-app             # owned by root, you may run it but not change it
exit
```
- `drwx------` na tuđem domu: vlasnik ima `rwx`, grupa i ostali ništa.
- U grupi `docker` niste namjerno: tko smije razgovarati s Dockerom, može pokrenuti kontejner s cijelim diskom poslužitelja (`-v /:/host`) i postati root.
- `sudo -l` pokazuje tri pravila: `NOPASSWD: ALL` (Googleov agent svakom korisniku iz metapodataka da sve), pa `!ALL` (nastavnik je to zabranio), pa `(root) NOPASSWD: /usr/local/bin/deploy-app ""`. sudo primijeni **zadnje** pravilo koje odgovara naredbi: smijete pokrenuti točno `deploy-app`, kao root, bez argumenata, i ništa drugo. To je ono što će raditi i GitHub Actions.

---

## 4. Isporuka iz GitHub Actionsa

Cilj: spojeni PR u `main` → workflow se SSH-om spoji na VM → `sudo deploy-app` povuče `main` vašeg repozitorija, izgradi `Dockerfile` i pokrene kontejner `app-<korisnik>` → Caddy ga poslužuje na `https://34.154.163.172.nip.io/<korisnik>/`.

```text
merge PR ─► push to main ─► deploy.yml: test ─► deploy ── ssh <korisnik>@34.154.163.172 sudo deploy-app ──► VM
                                                                                                          │
            git fetch + reset --hard origin/main ◄── deploy-app (root) ───────────────────────────────────┘
            docker compose -p <korisnik> up --build ─► app-<korisnik>:8000 ◄── Caddy /<korisnik>/
```

### 4.1 Repozitorij iz predloška
```bash
cd ~
gh repo create unipu-pro/ssh-deploy-"$login" \
    --template unipu-pro/praktikum-ssh-deploy-template --private --clone
cd ssh-deploy-"$login"
ls -a
```
Predložak je mala FastAPI aplikacija (`main.py`): na `/` vraća `{"user": ..., "message": ...}`, gdje je `user` iz varijable okoline `APP_USER`.

Lokalno (Docker):
```bash
docker compose up --build -d
curl http://localhost:8000/                 # {"user":"local","message":"Hello from the course VM!"}
docker compose down
```

**Prva isporuka ručno.** Prije CI-ja provjerimo da VM-ova strana radi, s vašim osobnim ključem:
```bash
ssh praktikum-vm sudo deploy-app
```
U izlazu se vidi `git` (povlačenje `main`), izgradnja slike i `done: container app-<korisnik> is running`. Otvorite `https://34.154.163.172.nip.io/<korisnik>/` u pregledniku. `deploy-app` sam zna tko ste (sudo mu preda vaše ime u `SUDO_USER`), pa ne možete isporučiti tuđi repozitorij.

### 4.2 Tajne i varijable repozitorija
CI ključ je već na VM-u (poslali ste ga u koraku 1). Runner treba privatni CI ključ, adresu, korisnika i otisak ključa poslužitelja:
```bash
gh secret set SSH_PRIVATE_KEY < ~/.ssh/praktikum_ci_ed25519
gh variable set VM_HOST --body "34.154.163.172"
gh variable set VM_USER --body "$login"

ssh-keygen -lF 34.154.163.172 | grep -o 'SHA256:[^ ]*'      # the same as on the projector in step 2.1?
gh variable set VM_FINGERPRINT --body "$(ssh-keygen -lF 34.154.163.172 | grep -o 'SHA256:[^ ]*')"
gh secret list
gh variable list
```
- `VM_FINGERPRINT` je otisak iz **vašeg** `known_hosts`, koji ste u koraku 2.1 usporedili s otiskom s projektora. Zato runner ne mora vjerovati nikome na prvu.
- **Nikad** bez `fingerprint` (ni `-o StrictHostKeyChecking=no` ni `ssh-keyscan` u običnom `ssh`u): to je "vjeruj svakome tko se javi na toj adresi", tj. otvorena vrata za man-in-the-middle.
- Privatni ključ ide samo u **secret** (šifriran, maskiran u logu). IP, korisnik i otisak nisu tajni (otisak je hash **javnog** ključa), pa su **variables**.

### 4.3 Workflow
```bash
git checkout -b feature/ssh-deploy
mkdir -p .github/workflows
```
Napraviti `.github/workflows/deploy.yml`:
```yaml
# Week 7: test the app, then deploy it to the course VM over SSH.
#   test     pytest on the runner (also on every pull request)
#   deploy   only after a push to main (a merged PR) or the Run workflow button:
#            appleboy/ssh-action runs `sudo deploy-app` on the VM; the VM fetches main of
#            THIS repository, builds it and restarts the container app-<user>
# Repository settings (Settings -> Secrets and variables -> Actions):
#   secret   SSH_PRIVATE_KEY   the CI private key (praktikum_ci_ed25519, no passphrase)
#   variable VM_HOST           the VM's IP address
#   variable VM_USER           your Linux user on the VM
#   variable VM_FINGERPRINT    SHA256 fingerprint of the VM's host key, verified in step 2.1
name: deploy

on:
  pull_request:
  push:
    branches:
      - main
  workflow_dispatch:                # "Run workflow" button: deploy main again without a commit

permissions:
  contents: read

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7

      - uses: actions/setup-python@v7
        with:
          python-version: "3.13"
          cache: pip
          cache-dependency-path: requirements*.txt

      - name: Install dependencies
        run: pip install -r requirements-dev.txt

      - name: Unit tests
        run: python -m pytest -v

  deploy:
    needs: test
    if: github.event_name != 'pull_request'    # the VM always runs main, so a PR only tests
    runs-on: ubuntu-latest
    steps:
      - name: Deploy on the VM
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ vars.VM_HOST }}
          username: ${{ vars.VM_USER }}
          key: ${{ secrets.SSH_PRIVATE_KEY }}
          # Without a fingerprint the action trusts ANY server at that address
          # (like StrictHostKeyChecking=no). With it, a different host key stops the run.
          fingerprint: ${{ vars.VM_FINGERPRINT }}
          script: sudo deploy-app

      - name: Smoke test
        env:
          VM_HOST: ${{ vars.VM_HOST }}
          VM_USER: ${{ vars.VM_USER }}
        run: |
          curl --fail --silent --show-error \
            --retry 5 --retry-delay 3 --retry-all-errors \
            "https://${VM_HOST}.nip.io/${VM_USER}/"
          echo "### Deployed: https://${VM_HOST}.nip.io/${VM_USER}/" >> "$GITHUB_STEP_SUMMARY"
```
- [`appleboy/ssh-action`](https://github.com/appleboy/ssh-action) je gotova akcija: spoji se SSH-om s ključem iz `key`, provjeri otisak iz `fingerprint` i izvrši `script`. Ako naredba na VM-u završi greškom (npr. `deploy-app` ne uspije), job je crven. Isto bismo mogli napisati i sami s `ssh` u koraku `run:`; akcija samo skraćuje workflow.
- Privatni ključ ide kao `with:` ulaz akcije: GitHub ga maskira u logu i nigdje ga ne zapisuje u repozitorij.
- `deploy` se **ne** pokreće na PR-u: `deploy-app` uvijek isporučuje `main`, pa bi isporuka iz PR-a samo ponovila staru verziju.

U `main.py` promijenite poruku, da se vidi da je stigla nova verzija:
```python
MESSAGE = "Deployed over SSH by GitHub Actions!"
```
```bash
git add .github/workflows/deploy.yml main.py
git commit -m "feat: deploy to the course VM over SSH"
git push -u origin feature/ssh-deploy
```

---

## 5. PR, pitanja i provjera

```bash
gh pr create --base main --title "feat: deploy to the course VM over SSH" --body-file - <<'EOF'
Adds `.github/workflows/deploy.yml`: tests on every PR, deploy over SSH (`sudo deploy-app`) after a push to `main`.

## Pitanja
1. ...
2. ...
EOF
gh pr checks --watch                        # only "test" runs on the PR
gh pr merge --merge --delete-branch
gh run watch                                # test, then deploy (push to main)
```
Otvorite `https://34.154.163.172.nip.io/<korisnik>/`: poruka je nova. U sažetku runa je poveznica.

### 5.1 Datoteke kroz aplikaciju
Aplikacija iz predloška ima još dva endpointa. Oba su `GET`, pa rade izravno iz adresne trake preglednika:

| Adresa | Što radi |
|---|---|
| `/<korisnik>/write/hello?text=Pozdrav` | zapiše tekst u datoteku `hello.txt`, vrati `{"name": "hello", "bytes": 7}` |
| `/<korisnik>/read/hello` | vrati `{"name": "hello", "content": "Pozdrav"}`, a za nepostojeću datoteku `404` |

Kod je u `storage.py` (`write_text`, `read_text`): datoteke idu u `/data` kontejnera. Nastavnikov override na VM-u tamo montira **vaš** `~/data` i pokreće kontejner kao vaš korisnik, pa su datoteke vaše:
```bash
ssh praktikum-vm 'ls -l ~/data && cat ~/data/hello.txt'
sftp praktikum-vm <<< 'get data/hello.txt from-app.txt'     # the same file, now on your laptop
```
Pokrenite isporuku ponovno (`gh workflow run deploy`, pa `gh run watch`) i opet otvorite `/read/hello`: kontejner je novi, a datoteka je i dalje tu, jer je na disku VM-a, a ne u kontejneru.

> **Tjedan 8:** iste dvije funkcije u `storage.py` pisat će i čitati iz object storagea preko njegovog REST API-ja (`PUT` i `GET` na bucket). Endpointi i preglednik ostaju isti.

Tekst u query stringu (`?text=...`) završava u logovima (Caddy, preglednik, povijest): dobar je za bilješke, ali **nikad** za lozinku ili token.

### Pitanja za razumijevanje (odgovore napišite u opis PR-a)
1. CI ključ nema passphrase i nalazi se u GitHub secretu. Što sve napadač može ako dođe do njega, a što ne može? Koje su dvije stvari na VM-u ograničile štetu? Kako biste ga opozvali?
2. Zašto u workflowu ne koristimo `ssh -o StrictHostKeyChecking=no` ni `ssh-keyscan 34.154.163.172`, iako bi "radilo"? Što bi se dogodilo da netko preusmjeri promet za `34.154.163.172` na svoj poslužitelj?

---

## Česti problemi

| Poruka | Uzrok i rješenje |
|---|---|
| `Permission denied (publickey)` | Ključ još nije dodan na VM (pričekajte nastavnika) ili `ssh` nudi krivi ključ: `ssh -v praktikum-vm` i potražite `Offering public key`; provjerite `IdentityFile` i `IdentitiesOnly yes` |
| Korisnik na VM-u se zove drukčije nego login | Komentar ključa nije bio login (`-C`). Popravite komentar u `.pub`, pošaljite ponovno |
| `WARNING: UNPROTECTED PRIVATE KEY FILE!` | `chmod 600 ~/.ssh/praktikum_ed25519` (na WSL-u ključ mora biti u Linux domu, ne na `/mnt/c/...`) |
| `WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!` | Ključ poslužitelja nije onaj iz `known_hosts`. Ne brišite liniju naslijepo: pitajte nastavnika je li VM ponovno napravljen. Tek tada `ssh-keygen -R 34.154.163.172` i ponovno provjerite otisak |
| `Could not open a connection to your authentication agent` | Agent ne radi u ovoj ljusci: `eval "$(ssh-agent -s)"` |
| `sudo: a password is required` | Pokrenuli ste nešto drugo osim točno `sudo deploy-app` (npr. s argumentom): to nije dopušteno |
| Workflow: `ssh: handshake failed: ssh: host key fingerprint mismatch` | `VM_FINGERPRINT` nije otisak VM-a (prazan, s razmakom ili za drugi ključ): ponovite `gh variable set VM_FINGERPRINT ...` iz koraka 4.2 i usporedite s otiskom s projektora |
| Workflow: `ssh: no key found` ili `unable to authenticate` | U `SSH_PRIVATE_KEY` je javni ključ, kopija je oštećena ili CI ključ još nije dodan na VM: postavite ga ponovno sa `gh secret set SSH_PRIVATE_KEY < ~/.ssh/praktikum_ci_ed25519` |
| `deploy-app`: `Repository not found` | Repozitorij se ne zove točno `ssh-deploy-<korisnik>` ili nije u organizaciji `unipu-pro` |
| `/write/...`: `422 Unprocessable Entity` | Ime datoteke smije imati samo mala slova, brojke i `-` (bez `.`, `/` i razmaka), a `?text=` je obavezan |
| `/write/...`: `500` i u logu `PermissionError: '/data/...'` | Kontejner ne može pisati u `~/data`: pokrenite isporuku ponovno (`deploy-app` mapu napravi i postavi vlasnika); ako ste `~/data` sami mijenjali, `chmod 700 ~/data` |
| `502` na `https://34.154.163.172.nip.io/<korisnik>/` | Kontejner ne radi: `ssh praktikum-vm sudo deploy-app` i pročitajte izlaz (npr. greška u `Dockerfile`u ili `main.py`) |
