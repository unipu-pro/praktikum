#!/usr/bin/env bash
# create-vm.sh: create the course VM on GCP (run on the instructor's computer with gcloud).
# Usage: ./create-vm.sh [project-id]
# Region europe-west8 (Milan) is the region closest to Zagreb (week 6).
# e2-medium (4 GB) while students build images; planned downsize to e2-small (2 GB) around 2027-01-19:
#   gcloud compute instances stop praktikum-vm --zone europe-west8-a
#   gcloud compute instances set-machine-type praktikum-vm --zone europe-west8-a --machine-type e2-small
#   gcloud compute instances start praktikum-vm --zone europe-west8-a
set -euo pipefail

PROJECT="${1:-$(gcloud config get-value project)}"
REGION=europe-west8
ZONE=europe-west8-a
NAME=praktikum-vm

# A static external IP: students write it into ~/.ssh/config and GitHub variables once.
# Reused if it already exists (e.g. kept by ./destroy-vm.sh --keep-ip).
gcloud compute addresses describe "${NAME}-ip" --project "$PROJECT" --region "$REGION" >/dev/null 2>&1 \
    || gcloud compute addresses create "${NAME}-ip" --project "$PROJECT" --region "$REGION"

# enable-oslogin=FALSE: users come from SSH keys in instance metadata (added by the instructor).
# block-project-ssh-keys=TRUE: only this VM's own keys create users, not project-wide keys.
gcloud compute instances create "$NAME" \
    --project "$PROJECT" \
    --zone "$ZONE" \
    --machine-type e2-medium \
    --image-family debian-12 \
    --image-project debian-cloud \
    --boot-disk-size 20GB \
    --address "${NAME}-ip" \
    --tags praktikum-web \
    --metadata enable-oslogin=FALSE,block-project-ssh-keys=TRUE

# Ports 80 and 443 for Caddy (80: Let's Encrypt challenge and redirect, 443: HTTPS). Port 22 is already open to 0.0.0.0/0 by the default network's
# rule default-allow-ssh (GitHub-hosted runners connect from changing addresses).
gcloud compute firewall-rules create praktikum-allow-http \
    --project "$PROJECT" \
    --network default \
    --direction INGRESS \
    --allow tcp:80,tcp:443 \
    --source-ranges 0.0.0.0/0 \
    --target-tags praktikum-web

gcloud compute instances describe "$NAME" --project "$PROJECT" --zone "$ZONE" \
    --format 'value(networkInterfaces[0].accessConfigs[0].natIP)'
