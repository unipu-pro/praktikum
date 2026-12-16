# Vježba (80 min): prva infrastruktura iz koda

Do sada je sve na GCP-u nastajalo klikom u konzoli. Danas svatko od vas stvara novi repozitorij `tf-gcp-vjezba-<korisnik>` i u njemu opisuje Terraform kodom **bucket**, jednu **datoteku** u njemu i dvije **tajne** u Secret Manageru. Terraform pokrećete sa svog laptopa, kao sebe (svojim Google računom). Kod se mijenja PR-om, kao i aplikacija u prošlim tjednima: plan ide u opis PR-a, a `apply` pokrećete tek nakon merge-a, s grane `main`. Vrijednosti tajni su samo na vašem laptopu, nikad u gitu.

```text
laptop:  gcloud auth application-default login ──► ADC file (you) ──► terraform plan / apply
         secrets.auto.tfvars (values of the secrets, NOT in git)

git:     unipu-pro/tf-gcp-vjezba-<korisnik>: feature/iac ──► PR (plan in the description) ──► merge ──► main ──► terraform apply

result:  gs://unipu-praktikum-<korisnik>-iac/hello.txt
         Secret Manager: app-<korisnik>-api-token, app-<korisnik>-db-password
state:   gs://tf-gcp-tfstate/<korisnik>/default.tfstate
```

> ### 🎯 Ishod vježbe
> Bucket `unipu-praktikum-<korisnik>-iac` s datotekom `hello.txt` i tajne `app-<korisnik>-api-token` i `app-<korisnik>-db-password` nastali su iz Terraform koda u repozitoriju `tf-gcp-vjezba-<korisnik>`, a ne klikom. Stanje je u `gs://tf-gcp-tfstate/<korisnik>/`. Promjena infrastrukture je PR s planom u opisu i `apply` nakon merge-a, a vrijednosti tajni nisu u repozitoriju.
>
> **Kriteriji prihvaćanja:**
> 1. Repozitorij `unipu-pro/tf-gcp-vjezba-<korisnik>` postoji. Spojen PR s grane `feature/iac`: u korijenu repozitorija su `versions.tf`, `variables.tf`, `terraform.tfvars`, `main.tf`, `outputs.tf`, `files/hello.txt`, `.gitignore`, `secrets.auto.tfvars.example` i `.terraform.lock.hcl`; `secrets.auto.tfvars` **nije** u repozitoriju. U opisu PR-a je plan s `Plan: 6 to add`.
> 2. Nakon merge-a `terraform apply` s `main` je prošao; u konzoli se vide bucket, `hello.txt` i obje tajne. Ponovljeni `terraform apply` kaže `No changes`.
> 3. Spojen PR s grane `feature/iac-change`: nova verzija `hello.txt` i nova vrijednost jedne tajne, s planom u opisu koji to pokazuje, te `apply` nakon merge-a.
> 4. Poruke commitova i naslovi PR-ova slijede Conventional Commits; u opisu PR-a `feature/iac-change` su odgovori na tri pitanja za razumijevanje.
>
> **Predaja:** dva spojena PR-a u repozitoriju `tf-gcp-vjezba-<korisnik>` (`feature/iac`, `feature/iac-change`), s planom u opisu svakog.

| Korak | Okvirno |
|---|---|
| 1. Prijava na GCP i Terraform | 10 min |
| 2. Repozitorij, kod i plan: PR 1 | 35 min |
| 3. Merge i `apply` | 15 min |
| 4. Promjena: PR 2 | 20 min |

**Oznake u uputama:** `<korisnik>` je vaš GitHub login malim slovima (isti kao `VM_USER` iz tjedna 7). Radite na laptopu (WSL ili macOS). Trebate `gh` (tjedan 1), `gcloud` (tjedan 6) i **Terraform** (<https://developer.hashicorp.com/terraform/install>; macOS: `brew tap hashicorp/tap && brew install hashicorp/tap/terraform`, WSL: apt repozitorij s iste stranice).

---

## 1. Prijava na GCP i Terraform

U projektu `unipu-praktikum` ste principali sa svojim Google računom i smijete stvarati buckete i tajne. Terraform ne zna tko ste: treba mu vjerodajnica. Koristimo **Application Default Credentials (ADC)**: `gcloud` jednom zapiše vaš račun u datoteku, a Google provider i GCS backend iz nje sami dobivaju (i obnavljaju) token.

```bash
terraform version                       # Terraform v1.17.x
gcloud auth login                       # gcloud itself (if not already logged in since week 8)
gcloud config set project unipu-praktikum
gcloud auth application-default login   # ADC for Terraform: opens the browser, log in with your university account
gcloud storage ls gs://tf-gcp-tfstate   # the state bucket the instructor prepared
```

ADC je datoteka `~/.config/gcloud/application_default_credentials.json` (WSL i macOS). Vrijedi u svakom terminalu dok je ne opozovete (`gcloud auth application-default revoke`), pa je prijava jednokratna. U ovom kolegiju na laptopu je koristi **samo Terraform**: aplikacija u kontejneru je ne vidi. Datoteku ne kopirajte nikamo i nikad je ne commitajte: tko je ima, radi kao vi.

---

## 2. Repozitorij, kod i plan: PR 1

Infrastruktura dobiva **svoj repozitorij**, odvojen od aplikacije: ima drugačiji ritam promjena, druge recenzente i drugačija prava (tko smije pokrenuti `apply`). Stvorite ga u organizaciji kolegija, s početnim `README.md` da grana `main` odmah postoji:

```bash
gh repo create unipu-pro/tf-gcp-vjezba-<korisnik> --private --add-readme --clone
cd tf-gcp-vjezba-<korisnik>
git checkout -b feature/iac
mkdir -p files
```

Sve datoteke u nastavku idu u **korijen** repozitorija i sve naredbe pokrećete iz njega.

### 2.1 `versions.tf`: Terraform, provider i backend
Backend kaže gdje je stanje. Varijable u `backend` bloku nisu dopuštene, pa login pišete doslovno.

```hcl
# Which Terraform, which providers and where the state lives.
terraform {
  required_version = ">= 1.14"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0" # any 8.x, never 9.0 by surprise; the exact version is in .terraform.lock.hcl
    }
  }

  # The state is one JSON file in the course bucket: gs://tf-gcp-tfstate/<login>/default.tfstate
  # Next to it Terraform creates <login>/default.tflock while plan or apply runs (the lock).
  # A backend block cannot use variables, so the login is written here literally.
  backend "gcs" {
    bucket = "tf-gcp-tfstate"
    prefix = "<korisnik>"
  }
}

# No credentials here: the provider uses Application Default Credentials.
# In GitHub Actions they come from google-github-actions/auth (Workload Identity Federation).
provider "google" {
  project = var.project
  region  = var.region
}
```

### 2.2 `variables.tf` i `terraform.tfvars`
Login je javan i ide u `terraform.tfvars`. Vrijednosti tajni nemaju zadanu vrijednost ni mjesto u gitu: Terraform ih čita iz datoteke `secrets.auto.tfvars`, koja postoji samo na vašem laptopu (korak 2.5).

```hcl
variable "login" {
  description = "Your GitHub login in lowercase: your bucket and secrets are named after it"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,30}$", var.login))
    error_message = "Use your GitHub login in lowercase."
  }
}

variable "project" {
  description = "The course's GCP project"
  type        = string
  default     = "unipu-praktikum"
}

variable "region" {
  description = "Milan, the region closest to Zagreb (week 6)"
  type        = string
  default     = "europe-west8"
}

# The values of the secrets are NOT in git: they are in secrets.auto.tfvars on your laptop,
# which Terraform reads by itself and .gitignore keeps out of git.
# sensitive = true: plan and apply print (sensitive value) instead of the value.
variable "app_api_token" {
  type      = string
  sensitive = true
}

variable "app_db_password" {
  type      = string
  sensitive = true
}
```

```hcl
# Values of the variables in variables.tf. Terraform reads this file by itself.
# Only values that may be public: the secrets are in secrets.auto.tfvars (not in git).
login = "<korisnik>"
```

### 2.3 `main.tf`: bucket, datoteka i tajne
Redoslijed u datoteci nije bitan. Terraform iz referenci (`google_storage_bucket.files.name`, `each.value.id`) sam složi graf: prvo bucket pa datoteka, prvo tajna pa njena verzija.

```hcl
# ------------------------------------------------------------------ a bucket and one file
resource "google_storage_bucket" "files" {
  name                        = "unipu-praktikum-${var.login}-iac" # globally unique
  location                    = var.region
  uniform_bucket_level_access = true       # permissions only through IAM (week 8)
  public_access_prevention    = "enforced" # nothing in it can ever be public
  force_destroy               = true       # terraform destroy may delete it with its objects
}

resource "google_storage_bucket_object" "hello" {
  bucket       = google_storage_bucket.files.name # a reference: the bucket is created first
  name         = "hello.txt"
  source       = "${path.module}/files/hello.txt" # uploaded from the repository
  content_type = "text/plain; charset=utf-8"
}

# ------------------------------------------------------------------ secrets
# Secret names follow the course rule: prefix app-, here also your login (one shared project).
locals {
  secrets = {
    "app-${var.login}-api-token"   = var.app_api_token
    "app-${var.login}-db-password" = var.app_db_password
  }
}

# The secret is the container (name, location, IAM)...
resource "google_secret_manager_secret" "app" {
  for_each  = toset(keys(local.secrets)) # the names only: they are not sensitive
  secret_id = each.key

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

# ...and a version holds the value. A new value = a new version, the old one is destroyed.
resource "google_secret_manager_secret_version" "app" {
  for_each    = google_secret_manager_secret.app
  secret      = each.value.id
  secret_data = local.secrets[each.key]
}
```

### 2.4 `outputs.tf`, `files/hello.txt`, `.gitignore`

```hcl
output "bucket_url" {
  value = google_storage_bucket.files.url
}

output "hello_url" {
  description = "Readable only with a token (no public access): gcloud storage cat <this>"
  value       = "gs://${google_storage_bucket.files.name}/${google_storage_bucket_object.hello.name}"
}

output "secrets" {
  description = "Names only, never the values"
  value       = keys(google_secret_manager_secret.app)
}
```

```text
Pozdrav iz Terraforma!
```

```text
# Providers downloaded by terraform init (the lock file .terraform.lock.hcl IS committed)
.terraform/
# Plans and local state never go to git: the state lives in the bucket
*.tfplan
tfplan
plan.txt
*.tfstate
*.tfstate.*
# Values of the secrets stay on your laptop
secrets.auto.tfvars
```

Redak `secrets.auto.tfvars` u `.gitignore` je najvažniji redak ove vježbe: bez njega bi vrijednosti tajni završile u gitu.

### 2.5 `secrets.auto.tfvars`: vrijednosti tajni, samo na laptopu
Terraform sam učita svaku datoteku `*.auto.tfvars` u mapi. Vrijednosti izmislite (npr. `openssl rand -hex 16`).

```hcl
# Copy to secrets.auto.tfvars (not in git) and invent your own values, e.g. openssl rand -hex 16
app_api_token   = "change-me"
app_db_password = "change-me"
```

```bash
cp secrets.auto.tfvars.example secrets.auto.tfvars   # or create it directly, then edit the values
git status --short .                                 # secrets.auto.tfvars must NOT be listed
```

Datoteka `secrets.auto.tfvars.example` s vrijednostima `change-me` smije u git: pokazuje koje varijable trebaju, bez pravih vrijednosti.

### 2.6 `init`, `validate` i `plan`

```bash
terraform fmt              # rewrites the files in the canonical format
terraform init             # downloads the provider, connects to gs://tf-gcp-tfstate/<korisnik>/
terraform validate         # Success! The configuration is valid.
terraform plan -no-color > plan.txt
cat plan.txt
```

Očekujete:

```text
  # google_secret_manager_secret.app["app-<korisnik>-api-token"] will be created
  # google_secret_manager_secret.app["app-<korisnik>-db-password"] will be created
  # google_secret_manager_secret_version.app["app-<korisnik>-api-token"] will be created
      + secret_data = (sensitive value)
  ...
  # google_storage_bucket.files will be created
  # google_storage_bucket_object.hello will be created
Plan: 6 to add, 0 to change, 0 to destroy.
```

`init` je stvorio `.terraform.lock.hcl` s točnom verzijom providera i njegovim hashevima. Tu datoteku **commitate** (kao `requirements.txt` s fiksnim verzijama); mapu `.terraform/` ne. `plan` još ništa nije stvorio: samo je usporedio kod sa (praznim) stateom i stvarnim stanjem na GCP-u.

### 2.7 PR s planom u opisu

```bash
git add .
git status --short         # check: no secrets.auto.tfvars, plan.txt or .terraform/
git commit -m "<poruka po Conventional Commits>"
git push -u origin feature/iac
gh pr create --fill
```

U opis PR-a zalijepite sadržaj `plan.txt` u blok ` ```text `. Recenzent tako vidi **što će se dogoditi na GCP-u**, a ne samo diff koda. Spojite PR (`git merge` lokalno ili gumb, kao dosad).

---

## 3. Merge i `apply`

`apply` se pokreće samo s `main`: na GCP-u treba biti ono što je u `main`, a ne ono što je na nečijoj grani.

```bash
git checkout main && git pull
terraform apply            # shows the plan again and asks: Enter a value: yes
terraform output
```

Provjerite u konzoli:

1. **Cloud Storage → Buckets → `unipu-praktikum-<korisnik>-iac`**: objekt `hello.txt`. Kartica **Configuration**: lokacija europe-west8, *Public access: Not public*.
2. **Security → Secret Manager**: `app-<korisnik>-api-token` i `app-<korisnik>-db-password`, svaka s verzijom 1.
3. **Cloud Storage → `tf-gcp-tfstate` → `<korisnik>/`**: `default.tfstate`. Preuzmite ga i potražite `secret_data`: vrijednost tajne je u stateu **kao običan tekst**. `sensitive = true` skriva je samo u ispisu plana. Zato je state osjetljiv i nikad ne ide u git.
4. **Lock:** dok `apply` čeka na `yes`, u istom bucketu postoji `<korisnik>/default.tflock`. Nakon `apply`-a ga više nema.
5. **Idempotentnost:** pokrenite `terraform apply` još jednom. Piše `No changes. Your infrastructure matches the configuration.` i ne radi ništa.

---

## 4. Promjena: PR 2

Infrastruktura se mijenja isto kao što je nastala: kodom, PR-om i planom.

```bash
git checkout -b feature/iac-change
echo "Druga verzija, iz PR-a." >> files/hello.txt
# in secrets.auto.tfvars: a new value for app_api_token (rotation of the token)
terraform plan -no-color > plan.txt
git commit -am "<poruka po Conventional Commits>"
git push -u origin feature/iac-change
gh pr create --fill        # paste plan.txt into the description
```

U planu pronađite dvije promjene i zapišite koji simbol stoji uz svaku (`+`, `~`, `-/+`) i zašto:

- `google_storage_bucket_object.hello`: sadržaj datoteke se promijenio u gitu.
- `google_secret_manager_secret_version.app["app-<korisnik>-api-token"]`: u diffu PR-a nema ničega o tajni, a plan ipak vidi promjenu. Odakle?

Spojite PR, pa s `main` (`git checkout main && git pull`) pokrenite `terraform apply` i provjerite u konzoli: `hello.txt` ima novi sadržaj, a tajna `app-<korisnik>-api-token` ima verziju 2 (verzija 1 je uništena, *Destroyed*).

---

## Pitanja za razumijevanje (u opis PR-a `feature/iac-change`)

1. U koraku 3 drugi `apply` nije napravio ništa. Koja svojstva Terraforma to omogućuju i po čemu se to razlikuje od skripte s `gcloud storage buckets create`?
2. Vrijednost tajne nije u gitu, ali jest u `default.tfstate`. Tko sve može pročitati vaš state i što to znači za izbor backenda i prava na njemu?
3. U PR-u 2 plan je pokazao promjenu tajne koje nema u diffu. Što to znači za recenzenta PR-a i zašto se `apply` pokreće s `main`, a ne sa svoje grane?

## Kad zapne

| Simptom | Uzrok i rješenje |
|---|---|
| `could not find default credentials` ili `invalid_grant` | ADC ne postoji ili je opozvan: ponovite `gcloud auth application-default login` |
| `init`: `403 ... storage.objects.list` | ADC je za krivi račun (ponovite `gcloud auth application-default login` s fakultetskim računom) ili `prefix` u `backend` bloku nije vaš login |
| `plan`: `No value for required variable "app_api_token"` | nema `secrets.auto.tfvars` ili ste u krivoj mapi (naredbe se pokreću u korijenu repozitorija) |
| `git status` pokazuje `secrets.auto.tfvars` | nedostaje redak u `.gitignore`; datoteku **ne** commitajte |
| `Error acquiring the state lock` | drugi `plan` ili `apply` na vašem stateu još radi (drugi terminal?). Ako je prekinut: `terraform force-unlock <ID>` (ID je u poruci) |
| `apply`: `409 ... bucket already exists` | ime bucketa je globalno jedinstveno; provjerite `login` u `terraform.tfvars` |
