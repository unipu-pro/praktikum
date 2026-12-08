#!/usr/bin/env bash
# setup-vm.sh: prepare the course VM (Debian 12) for week 7. Run once, as root, from a copy
# of the vm-setup folder on the VM:
#   gcloud compute scp --recurse vm-setup praktikum-vm:~ --zone europe-west8-a
#   gcloud compute ssh praktikum-vm --zone europe-west8-a -- sudo ~/vm-setup/setup-vm.sh
# Afterwards write the GitHub token (step 4 at the end of this script prints how).
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID -eq 0 ]] || { echo "run as root: sudo $0" >&2; exit 1; }

# shellcheck source=/dev/null
source ./deploy.conf

echo "== 1. git, Docker Engine and the compose plugin (Docker's apt repository)"
apt-get update
apt-get install -y ca-certificates curl git
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
# shellcheck source=/dev/null
codename=$(. /etc/os-release && echo "$VERSION_CODENAME")
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian ${codename} stable" \
    > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
if id "$INSTRUCTOR" > /dev/null 2>&1; then
    usermod -aG docker "$INSTRUCTOR"         # only the instructor works with Docker directly
fi

echo "== 2. Guest agent: new users from metadata SSH keys do not join docker or adm"
install -m 0644 instance_configs.cfg /etc/default/instance_configs.cfg
systemctl restart google-guest-agent || true

echo "== 3. New home directories are private (0700)"
if grep -qE '^#?\s*HOME_MODE' /etc/login.defs; then
    sed -i -E 's/^#?\s*HOME_MODE.*/HOME_MODE\t0700/' /etc/login.defs
else
    printf 'HOME_MODE\t0700\n' >> /etc/login.defs
fi

echo "== 4. deploy-app, its compose override and the git askpass helper"
install -d -m 0755 /etc/deploy /usr/local/lib/deploy
install -m 0644 deploy.conf compose.override.yaml /etc/deploy/
install -m 0755 git-askpass /usr/local/lib/deploy/git-askpass
install -m 0755 deploy-app /usr/local/bin/deploy-app
install -d -m 0700 /srv/apps

echo "== 5. sudo: students may run only 'sudo deploy-app'"
tmp=$(mktemp)
sed "s/!andhrelja/!${INSTRUCTOR}/" zz-praktikum.sudoers > "$tmp"
visudo -cf "$tmp"
install -m 0440 "$tmp" /etc/sudoers.d/zz-praktikum
rm -f "$tmp"

echo "== 6. praktikum-guard every minute (docker/adm membership, private homes)"
install -m 0755 praktikum-guard /usr/local/sbin/praktikum-guard
install -m 0644 praktikum-guard.service praktikum-guard.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now praktikum-guard.timer

echo "== 7. sshd offers only the ed25519 host key: one fingerprint for students and for CI"
# Without this, clients may pick the ECDSA or RSA host key (Go's SSH client in
# appleboy/ssh-action prefers ECDSA), and the ed25519 fingerprint students verified would not match.
printf 'HostKey /etc/ssh/ssh_host_ed25519_key\n' > /etc/ssh/sshd_config.d/10-praktikum-hostkey.conf
sshd -t
systemctl reload ssh

echo "== 8. Reverse proxy (Caddy) on ports 80/443 and the Docker network web"
install -d -m 0755 /opt/praktikum-proxy
install -m 0644 proxy/compose.yaml proxy/Caddyfile /opt/praktikum-proxy/
docker compose --project-directory /opt/praktikum-proxy up --detach

echo
if [[ ! -s /etc/deploy/github-token ]]; then
    echo "Last step: paste the organisation's read-only fine-grained token, then press Enter and Ctrl-D:"
    echo "  sudo install -m 0600 -o root -g root /dev/stdin /etc/deploy/github-token"
fi
echo "Host key fingerprint to show the students:"
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
