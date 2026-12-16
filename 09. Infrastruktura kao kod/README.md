# Tjedan 9: Infrastruktura kao kod

Termin: blok A, predavanje (80 min) + pauza + blok B, vježba (80 min).

> **Ishod vježbe:** svaki student na vježbi stvara repozitorij `unipu-pro/tf-gcp-vjezba-<korisnik>` i u njemu Terraform kodom opisuje bucket `unipu-praktikum-<korisnik>-iac` s datotekom `hello.txt` i dvije tajne u Secret Manageru. Terraform se pokreće s laptopa, s vašim računom preko ADC-a (`gcloud auth application-default login`), a stanje je u `gs://tf-gcp-tfstate/<korisnik>/`. Promjena je PR s planom u opisu, a `apply` se pokreće nakon merge-a, s `main`. Vrijednosti tajni su samo u `iac/secrets.auto.tfvars` na laptopu, izvan gita. Kriteriji prihvaćanja su na vrhu [blok-b-vjezba.md](blok-b-vjezba.md).

| Datoteka | Sadržaj |
|---|---|
| [blok-a-predavanje.pptx](blok-a-predavanje.pptx) | Predavanje (80 min, 26 slajdova): IaC i HCL, idempotentnost i imutabilnost na DDL primjeru (`CREATE TABLE` i `CREATE TABLE IF NOT EXISTS`), alati na GCP-u; Terraform: licenca i OpenTofu, blokovi, sintaksa, state i lock, naredbe, čitanje plana, import, drift; prijava na GCP (ADC), `gcloud compute ssh` kroz IAP; vježba; provjera razumijevanja |
| [blok-b-vjezba.md](blok-b-vjezba.md) | Vježba (80 min, 4 koraka): 1. prijava na GCP i Terraform; 2. novi repozitorij, kod i plan (PR 1); 3. merge i `apply`; 4. promjena datoteke i tajne (PR 2) |
| `tf-gcp-vjezba-lab/` | Rješenje: repozitorij `tf-gcp-vjezba-<korisnik>` nakon PR-a 1 (za studenta `ana`); skriveno lokalnim `.gitignore` |

## Raspored vježbe (80 min)
| Korak u [blok-b-vjezba.md](blok-b-vjezba.md) | Okvirno |
|---|---|
| 1. Prijava na GCP i Terraform | 10 min |
| 2. Repozitorij, kod i plan: PR 1 | 35 min |
| 3. Merge i `apply` | 15 min |
| 4. Promjena: PR 2 | 20 min |

## Priprema
- **Nastavnik (dan prije):** bucket `tf-gcp-tfstate` (naredbe u `instructor-notes.md`, odjeljak 2).
- **Studenti:** članstvo u organizaciji `unipu-pro` s pravom stvaranja repozitorija, instalirani `gh`, `gcloud` i Terraform (<https://developer.hashicorp.com/terraform/install>).

## Predaja (praktični zadatak 9)
Dva spojena PR-a u repozitoriju `tf-gcp-vjezba-<korisnik>`, svaki s planom u opisu: `feature/iac` (`Plan: 6 to add`) i `feature/iac-change` (s odgovorima na tri pitanja za razumijevanje).
