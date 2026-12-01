#!/usr/bin/env bash
# destroy-vm.sh: delete everything create-vm.sh made (run on the instructor's computer with gcloud).
# Usage: ./destroy-vm.sh [project-id] [--keep-ip]
#   --keep-ip  keep the static IP (34.154.163.172): it is written into the lab, the deck, students'
#              ~/.ssh/config and GitHub variables. A kept but unused IP is billed by the hour.
# Deleted: the VM with its boot disk (all student apps, clones, Caddy certificates and
# /etc/deploy/github-token), the firewall rule praktikum-allow-http and, without --keep-ip, the static IP.
# Not touched: repositories on GitHub, the org token itself (revoke it on GitHub) and default-allow-ssh.
set -euo pipefail

PROJECT=""
KEEP_IP=false
for arg in "$@"; do
    case "$arg" in
        --keep-ip) KEEP_IP=true ;;
        *) PROJECT="$arg" ;;
    esac
done
PROJECT="${PROJECT:-$(gcloud config get-value project)}"
REGION=europe-west8
ZONE=europe-west8-a
NAME=praktikum-vm

echo "Project:  $PROJECT"
echo "Deleting: VM $NAME (with its disk), firewall rule praktikum-allow-http"
if [[ "$KEEP_IP" == true ]]; then
    echo "Keeping:  static IP ${NAME}-ip"
else
    echo "Deleting: static IP ${NAME}-ip (a new VM will get a different address)"
fi
read -r -p "Type the VM name ($NAME) to confirm: " answer
if [[ "$answer" != "$NAME" ]]; then
    echo "Aborted, nothing deleted."
    exit 1
fi

# Each step skips a resource that is already gone, so the script can be re-run after a failure.
if gcloud compute instances describe "$NAME" --project "$PROJECT" --zone "$ZONE" >/dev/null 2>&1; then
    # --delete-disks=all: also delete the boot disk, even if auto-delete was turned off
    gcloud compute instances delete "$NAME" --project "$PROJECT" --zone "$ZONE" \
        --delete-disks=all --quiet
else
    echo "VM $NAME not found, skipping."
fi

if gcloud compute firewall-rules describe praktikum-allow-http --project "$PROJECT" >/dev/null 2>&1; then
    gcloud compute firewall-rules delete praktikum-allow-http --project "$PROJECT" --quiet
else
    echo "Firewall rule praktikum-allow-http not found, skipping."
fi

if [[ "$KEEP_IP" == false ]]; then
    if gcloud compute addresses describe "${NAME}-ip" --project "$PROJECT" --region "$REGION" >/dev/null 2>&1; then
        gcloud compute addresses delete "${NAME}-ip" --project "$PROJECT" --region "$REGION" --quiet
    else
        echo "Static IP ${NAME}-ip not found, skipping."
    fi
fi

echo "Done. Remaining resources named praktikum*:"
gcloud compute instances list --project "$PROJECT" --filter "name~^praktikum" --format 'value(name)'
gcloud compute addresses list --project "$PROJECT" --filter "name~^praktikum" --format 'value(name,address)'
gcloud compute firewall-rules list --project "$PROJECT" --filter "name~^praktikum" --format 'value(name)'
