#!/usr/bin/env bash
# update-vm.sh: week 8 changes on the course VM. Run as root from a copy of this folder
# (setup-gcp.sh does both steps):
#   gcloud compute scp --recurse vm praktikum-vm:week8-vm --zone europe-west8-a
#   gcloud compute ssh praktikum-vm --zone europe-west8-a -- sudo bash week8-vm/update-vm.sh <bucket>
#
# Installs:
#   deploy.conf      GCS_BUCKET=<bucket>
#   deploy-app       exports GCS_BUCKET for the override
#   override         GCS_BUCKET for every app
# The apps read their secrets and the bucket themselves, with Application Default
# Credentials: the VM's service account (praktikum-app, attached by the instructor in the
# console in lab step 2) gives every container a token through the metadata server.
# There is no key and no secret on the VM.
# Running apps keep working; they get GCS_BUCKET at their next deploy.
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID -eq 0 ]] || { echo "run as root: sudo bash $0 <bucket>" >&2; exit 1; }
[[ $# -eq 1 ]] || { echo "usage: $0 <bucket>" >&2; exit 1; }
BUCKET=$1
CONF=/etc/deploy/deploy.conf

echo "== deploy.conf: GCS_BUCKET=${BUCKET}"
sed -i '/^GCS_BUCKET=/d' "$CONF"
echo "GCS_BUCKET=${BUCKET}" >> "$CONF"

echo "== deploy-app and compose override (week 8)"
install -m 0644 compose.override.yaml /etc/deploy/compose.override.yaml
install -m 0755 deploy-app /usr/local/bin/deploy-app

# An earlier version of week 8 provisioned secrets from the laptops (set-app-env).
# Remove it if it is still there: the apps now read their secrets themselves.
if [[ -e /etc/sudoers.d/zz-praktikum-secrets || -e /usr/local/bin/set-app-env ]]; then
    echo "== removing set-app-env, its sudoers rule and the env files"
    rm -f /etc/sudoers.d/zz-praktikum-secrets /usr/local/bin/set-app-env
    rm -rf /etc/deploy/apps
fi

docker compose version
