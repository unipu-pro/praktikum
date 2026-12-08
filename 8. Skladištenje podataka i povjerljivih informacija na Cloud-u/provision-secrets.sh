#!/usr/bin/env bash
# provision-secrets.sh: put the app's secrets from Secret Manager on the course VM.
#
# Run it on YOUR laptop, after
#   gcloud auth login
#   gcloud config set project <project>
# and with `ssh praktikum-vm` working (week 7). Download the current version and run it:
#   gh api -H "Accept: application/vnd.github.raw" \
#       "repos/unipu-pro/praktikum/contents/8.%20Skladi%C5%A1tenje%20podataka%20i%20povjerljivih%20informacija%20na%20Cloud-u/provision-secrets.sh" \
#       > provision-secrets.sh
#   bash provision-secrets.sh
#
# This is the infrastructure step, done by a person with their own identity (like
# `terraform apply`). The deploy workflow never sees a secret: it only runs `sudo deploy-app`.
#
#   1. for every line of SECRETS, read that version of the secret from Secret Manager
#      (as you: the instructor gave you the role Secret Manager Secret Accessor)
#   2. send them all, as one env file NAME=value, over SSH to `sudo set-app-env`, which
#      stores it root-only as /etc/deploy/apps/<your user>.env on the VM
#   3. the next deploy (`sudo deploy-app`, a push to main or "Run workflow") starts the
#      app with them as environment variables
#
# The values exist only in memory and in the SSH connection, never in a file on your laptop.
# This list is the whole truth: a variable removed here disappears from the VM.
set -euo pipefail

# <variable the app reads>=<secret in Secret Manager>:<version>
SECRETS=(
    "MESSAGE=app-message:1"
    "GCS_SA_KEY_B64=gcs-sa-key-b64:1"
)

# Read everything first: if one secret is missing, nothing is sent and the VM keeps the old file.
env_file=$(
    for line in "${SECRETS[@]}"; do
        name="${line%%=*}"
        secret="${line#*=}"
        version="${secret##*:}"
        secret="${secret%:*}"
        value=$(gcloud secrets versions access "$version" --secret "$secret") || exit 1
        printf "%s='%s'\n" "$name" "$value"
        echo "  ${name} <- ${secret} (version ${version})" >&2
    done
)

printf '%s\n' "$env_file" | ssh praktikum-vm sudo set-app-env
echo "Done. The app gets them at the next deploy: ssh praktikum-vm sudo deploy-app"
