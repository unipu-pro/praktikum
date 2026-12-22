# tf-gcp-vjezba-<login>

Terraform describes a bucket `unipu-praktikum-<login>-iac` with one file (`files/hello.txt`) and two secrets in Secret Manager, `app-<login>-api-token` and `app-<login>-db-password`. Terraform runs on your laptop with your own Application Default Credentials:

```bash
gcloud config set project unipu-praktikum
gcloud auth application-default login                # once: ADC with your own account
cp secrets.auto.tfvars.example secrets.auto.tfvars   # your values, not in git
terraform init
terraform plan        # paste the plan into the PR description
terraform apply       # only from main, after the merge
```

State: `gs://tf-gcp-tfstate/<login>/default.tfstate`.
