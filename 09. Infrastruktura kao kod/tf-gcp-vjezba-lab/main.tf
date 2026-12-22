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
