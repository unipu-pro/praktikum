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
    prefix = "ana"
  }
}

# No credentials here: the provider uses Application Default Credentials.
# In GitHub Actions they come from google-github-actions/auth (Workload Identity Federation).
provider "google" {
  project = var.project
  region  = var.region
}
