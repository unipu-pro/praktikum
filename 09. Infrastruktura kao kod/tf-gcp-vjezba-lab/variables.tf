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
