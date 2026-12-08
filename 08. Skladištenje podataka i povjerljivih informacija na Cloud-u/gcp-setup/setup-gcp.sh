#!/usr/bin/env bash
# setup-gcp.sh: week 8 infrastructure in the course's GCP project that the lab does NOT show.
# Run once on the instructor's computer (gcloud logged in as a project Owner), the day before.
# Safe to run again.
# Usage: ./setup-gcp.sh [project-id]
#
#   1. APIs: Cloud Storage, Secret Manager, IAM
#   2. bucket gs://<project>-files in europe-west8: uniform bucket-level access,
#      public access prevention (nothing in it can ever be public)
#   3. service account praktikum-app: the identity of the student apps, allowed to read and
#      write objects in this bucket only (no key is ever created for it)
#   4. the course VM: copies ./vm to ~/week8-vm (replacing an older copy) and runs
#      sudo bash ~/week8-vm/update-vm.sh <bucket>: GCS_BUCKET in deploy.conf, deploy-app,
#      compose override
#
# Everything else is done by hand in the console during the lab, on the projector
# (instructor-notes.md, section 3): the students' access, attaching praktikum-app to the VM
# (lab step 2), the secret app-message and its accessor role (lab step 3).
set -euo pipefail
cd "$(dirname "$0")"

PROJECT="${1:-$(gcloud config get-value project)}"
REGION=europe-west8
BUCKET="${PROJECT}-files"
APP_SA="praktikum-app@${PROJECT}.iam.gserviceaccount.com"
VM=praktikum-vm
ZONE=europe-west8-a

echo "== 1. APIs"
gcloud services enable --project "$PROJECT" \
    storage.googleapis.com \
    secretmanager.googleapis.com \
    iam.googleapis.com

echo "== 2. Bucket gs://${BUCKET}"
gcloud storage buckets describe "gs://${BUCKET}" --project "$PROJECT" >/dev/null 2>&1 \
    || gcloud storage buckets create "gs://${BUCKET}" \
        --project "$PROJECT" \
        --location "$REGION" \
        --default-storage-class STANDARD \
        --uniform-bucket-level-access \
        --public-access-prevention

echo "== 3. Service account of the apps: objects in this bucket, nothing else"
gcloud iam service-accounts describe "$APP_SA" --project "$PROJECT" >/dev/null 2>&1 \
    || gcloud iam service-accounts create praktikum-app --project "$PROJECT" \
        --display-name "praktikum-app (student apps)"
gcloud storage buckets add-iam-policy-binding "gs://${BUCKET}" \
    --member "serviceAccount:${APP_SA}" \
    --role roles/storage.objectUser > /dev/null

echo "== 4. Course VM: copy ./vm and run update-vm.sh"
# Remove the old copy first: scp --recurse into an existing directory would put the new
# files in week8-vm/vm/ and leave the old ones where update-vm.sh is run from.
gcloud compute ssh "$VM" --project "$PROJECT" --zone "$ZONE" -- rm -rf week8-vm
gcloud compute scp --recurse --project "$PROJECT" --zone "$ZONE" vm "${VM}:week8-vm"
gcloud compute ssh "$VM" --project "$PROJECT" --zone "$ZONE" -- sudo bash week8-vm/update-vm.sh "$BUCKET"

cat <<INFO

Done. For the board: project ${PROJECT}, bucket ${BUCKET}
Next, in the lab: students, the secret and the VM's service account in the console (instructor-notes.md, section 3)
INFO
