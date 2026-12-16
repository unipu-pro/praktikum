# Grupni projekt: Web searches

Rad u paru. Svi parovi dobivaju istu, potpuno ispravnu aplikaciju: prijava Google računom (Ory Kratos), a prijavljeni korisnik postavlja pitanja na koja Gemini odgovara uz pretragu weba (Google Search *grounding*). Svaki odgovor sprema se kao JSON objekt u Cloud Storage, a korisnik svoje pretrage može pregledati, ponovno pokrenuti s izmijenjenim upitom i obrisati.

Aplikaciju ne trebate programirati da bi radila. Vaš posao je ono oko nje: Google i GCP konfiguracija, cijela infrastruktura u **Terraformu** (tajne, bucket, identiteti, vlastiti VM, Workload Identity Federation, `.env`), CI/CD pipeline koji gradi slike i isporučuje ih na vaš VM, zakazane pretrage, rotacija tajne i na kraju vlastito proširenje.

![Arhitektura grupnog projekta](arhitektura-grupnog-projekta.svg)

> ### 🎯 Ishod projekta
> Dva repozitorija vaše grupe, aplikacija `unipu-pro/grupni-projekt-<grupa>` i infrastruktura `unipu-pro/tf-gcp-grupni-projekt-<grupa>`, isporučuju se sama: Terraform u GitHub Actions održava vaš GCP projekt, a nakon spajanja PR-a aplikacija se gradi, pusha na ghcr.io i podiže na vašem VM-u na `https://<IP>.nip.io`. Aplikaciju ste proširili barem jednom novom funkcionalnošću.
>
> **Kriteriji prihvaćanja:**
> 1. Oba repozitorija su iz predložaka, promjene ulaze u `main` samo kroz PR-ove (Conventional Commits).
> 2. Sve osim koraka 1 do 3 i vrijednosti tajni je u Terraformu, koji radi u GitHub Actions (`plan` na PR-u, `apply` na *Run workflow*) i ne pokazuje razlike.
> 3. Aplikacija radi lokalno i na VM-u; na VM-u `/api/health` vraća `"storage": "gcs"` i verziju zadnjeg commita.
> 4. U repozitorijima i postavkama GitHuba nema nijedne tajne ni ključa; aplikacija do Vertex AI i bucketa dolazi preko ADC-a, s minimalnim pravima.
> 5. Dockerfileovi su vaši, slike se grade samo u CI-ju, VM ih samo povlači.
> 6. Zakazane pretrage rade svakih 6 sati, a tajna OAuth klijenta je rotirana bez prekida rada.
> 7. Proširenje: barem jedna nova funkcionalnost s testovima, kroz PR.
>
> **Predaja:** oba repozitorija i aplikacija koja radi na vašem VM-u. Projekt predstavljate u 14. tjednu.

| Datoteka | Sadržaj |
|---|---|
| [upute-gcp.md](upute-gcp.md) | Naznake po koracima: portal (1 do 3), Terraform (4 do 10), Dockerfileovi i CI/CD, zakazane pretrage, rotacija |
| [template-grupni-projekt/](template-grupni-projekt/) | Sadržaj predloška aplikacije `unipu-pro/template-grupni-projekt` (Next.js frontend, FastAPI backend, Kratos, compose datoteke, `deploy.sh`, README na engleskom; Dockerfileove pišete vi) |
| [template-tf-gcp-grupni-projekt/](template-tf-gcp-grupni-projekt/) | Sadržaj predloška infrastrukture `unipu-pro/template-tf-gcp-grupni-projekt` (provideri, varijable, `locals.tf`, predlošci `.env` i startup skripte; ostalo pišete vi) |

## Grupe

| Grupa | Aplikacija | Infrastruktura | Terraform state |
|---|---|---|---|
| `dockerice` | `unipu-pro/grupni-projekt-dockerice` | `unipu-pro/tf-gcp-grupni-projekt-dockerice` | `gs://unipu-praktikum-tfstate/dockerice` |
| `rozice` | `unipu-pro/grupni-projekt-rozice` | `unipu-pro/tf-gcp-grupni-projekt-rozice` | `gs://unipu-praktikum-tfstate/rozice` |
| `avioni` | `unipu-pro/grupni-projekt-avioni` | `unipu-pro/tf-gcp-grupni-projekt-avioni` | `gs://unipu-praktikum-tfstate/avioni` |

Svaka grupa ima svoj GCP projekt (napravio ga je nastavnik, oba člana imaju ulogu *Owner*) i u njemu svoj VM `app-vm` s vlastitom IP adresom. Adresa aplikacije je `https://<IP>.nip.io`: IP adresu dobivate iz Terraforma, a Caddy na VM-u za nju sam dobije certifikat.
