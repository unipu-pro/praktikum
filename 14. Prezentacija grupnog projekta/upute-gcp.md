# Grupni projekt: upute

Ovo su naznake, ne recept: svaki korak kaže **što** treba postići i **gdje** tražiti. Sve što ste radili od 5. do 9. tjedna ovdje se koristi zajedno.

`<grupa>` je ime vaše grupe (`dockerice`, `rozice` ili `avioni`). Nastavnik vam je dao GCP projekt (oboje ste *Owner*) i prefiks `<grupa>/` u bucketu `gs://unipu-praktikum-tfstate` za Terraform state.

## 1. Repozitoriji iz predložaka

U organizaciji `unipu-pro`, *Use this template* → *Create a new repository*:
- [`template-grupni-projekt`](https://github.com/unipu-pro/template-grupni-projekt) → `grupni-projekt-<grupa>`, **Public**;
- [`template-tf-gcp-grupni-projekt`](https://github.com/unipu-pro/template-tf-gcp-grupni-projekt) → `tf-gcp-grupni-projekt-<grupa>`, **Private**.

U oba: *Settings* → *Collaborators and teams* → kolega kao **Maintain**.

## 2. API-ji

Konzola, projekt grupe → *APIs & Services* → *Library* → *Enable*: Compute Engine, Secret Manager, Vertex AI, IAM, IAM Service Account Credentials, Security Token Service, Cloud Resource Manager, Cloud Identity-Aware Proxy.

## 3. OAuth klijent

Konzola → *Google Auth Platform*: *Branding*, *Audience* (*External*, ostaje *Testing*, test useri: vas dvoje i nastavnik), *Clients* → *Web application*. Redirect URI je `<APP_PUBLIC_URL>/kratos/self-service/methods/oidc/callback/google`: zasad za `http://localhost:8080`, a za VM kad znate njegovu IP adresu.

> **⚠️ Kopirajte Client ID i Client secret odmah.** Google tajnu pokazuje samo jednom, pri stvaranju. Trebat će vam u koraku 4.a.

## 4. do 10. Infrastruktura u Terraformu

Sve ostalo je kod u `tf-gcp-grupni-projekt-<grupa>`. Svaka `.tf` datoteka navodi svoj korak i resurse o kojima treba čitati, a `locals.tf`, `variables.tf` i `templates/` su gotovi.

| Korak | Što treba postići | Datoteka |
|---|---|---|
| 4 | tajne iz `locals.tf` u Secret Manageru | `secrets.tf` |
| 5 | privatni bucket za pretrage | `storage.tf` |
| 6 | tajne Kratosa | `kratos.tf` |
| 7 | service account VM-a s minimalnim pravima, koji smijete „glumiti" lokalno | `identity.tf` |
| 8 | najmanji VM s vlastitom javnom IP adresom, HTTPS za sve, SSH samo kroz IAP | `vm.tf` |
| 9 | GitHub Actions bez ključeva, za oba repozitorija (tjedan 9) | `wif.tf` |
| 10 | `.env` aplikacije za VM i za laptop | `env.tf` |

**4.a Vrijednosti tajni.** Terraform pravi tajnu, ali ne i njezinu vrijednost: vrijednost bi inače bila u kodu i u stateu. Vrijednosti dviju tajni OAuth klijenta upišite u konzoli (*Secret Manager* → tajna → *New version*). Ako ste neki objekt već napravili ručno, Terraform javlja `already exists`. Tada ga ili **importajte** (`import` blok, tjedan 9), ili ga **obrišite** i pustite Terraform da ga napravi.

**6. Kratos je iznimka.** Kratos ne zna čitati Secret Manager, pa njegove tajne (i one OAuth klijenta koje koristi) idu izravno u `.env`. Zato `.env` nikad ne ide u git.

**10. Sve iz `.env`.** Aplikacija i servisi konfiguriraju se isključivo varijablama iz `.env`, sve s prefiksom `APP_`. Popis i zadane vrijednosti su u `.env.example` aplikacije. Terraform ga ne piše kao datoteku (u GitHub Actions nema vašeg laptopa), nego u metapodatke projekta.

**Prvi `apply`** pokrećete s laptopa (`gcloud auth application-default login`), jer on tek pravi identitet s kojim će Terraform raditi u GitHub Actions. Nakon toga: `terraform plan` na PR-u, `apply` na *Run workflow* (tjedan 9).

## 11. Dockerfileovi i CI/CD

1. Napišite `backend/Dockerfile` i `web/Dockerfile` (zahtjevi su u komentarima tih datoteka).
2. Aplikacija: na PR-u testovi i build slika. Nakon spajanja u `main` slike idu na `ghcr.io/unipu-pro/grupni-projekt-<grupa>/<servis>:<commit sha>` (javni paketi), a VM ih isporučuje kroz `deploy.sh`. Smoke test provjerava da `/api/health` vraća verziju tog commita.
3. Infrastruktura: `plan` na PR-u, `apply` na *Run workflow*.

Nijedan workflow ne koristi tajne iz postavki GitHuba. Gdje gledati: `deploy.sh` i README aplikacije, tjedni 5 (ghcr.io) i 9 (WIF, IAP, Terraform u Actions).

## 12. Zakazane pretrage

Svakih 6 sati aplikacija sama pretražuje pojmove po vašem izboru. Backend već ima `POST /internal/scheduled-searches`, dostupan samo unutar Docker mreže (README aplikacije). Dodajte servis u `compose.yaml` koji ga poziva po rasporedu, a pojmove zadajte kroz Terraform.

Za prezentaciju: koje druge načine znate (GitHub Actions `schedule`, cron na VM-u, Cloud Scheduler) i zašto ste izabrali svoj?

## 13. Rotacija tajne

Rotirajte tajnu OAuth klijenta tako da aplikacija cijelo vrijeme radi, a stara vrijednost na kraju više ne vrijedi nigdje. Verzija tajne je zapisana u `locals.tf`.
