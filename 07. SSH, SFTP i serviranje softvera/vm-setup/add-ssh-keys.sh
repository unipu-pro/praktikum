#!/usr/bin/env bash
# add-ssh-keys.sh: add many students' public keys to the VM's metadata at once
# (the same thing as Edit -> SSH Keys -> Add item in the console, without the clicking).
# Usage: ./add-ssh-keys.sh keys.txt [instance] [zone]
#   keys.txt: one public key per line, the comment is the Linux user name:
#     ssh-ed25519 AAAAC3Nza... ana
# The metadata value ssh-keys holds ALL keys; add-metadata replaces it, so the existing keys
# are read first and kept.
set -euo pipefail

KEYS_FILE="$1"
INSTANCE="${2:-praktikum-vm}"
ZONE="${3:-europe-west8-a}"
merged=$(mktemp)
trap 'rm -f "$merged"' EXIT

gcloud compute instances describe "$INSTANCE" --zone "$ZONE" --format json \
    | python3 -c '
import json, sys
items = json.load(sys.stdin).get("metadata", {}).get("items", [])
print(next((i["value"] for i in items if i["key"] == "ssh-keys"), ""))
' > "$merged"

while read -r type key user _; do
    [[ -z ${type:-} || $type == \#* ]] && continue
    line="${user}:${type} ${key} ${user}"
    if grep -qF "${type} ${key}" "$merged"; then
        echo "already there: ${user}"
    else
        echo "$line" >> "$merged"
        echo "added: ${user}"
    fi
done < "$KEYS_FILE"

sed -i '/^$/d' "$merged"
gcloud compute instances add-metadata "$INSTANCE" --zone "$ZONE" --metadata-from-file ssh-keys="$merged"
