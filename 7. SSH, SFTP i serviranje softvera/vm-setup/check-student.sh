#!/usr/bin/env bash
# check-student.sh: show what a student may do on the VM. Run on the VM: sudo ./check-student.sh ana
# Expected: groups without docker/adm/google-sudoers effect, home 0700,
# sudo only "(root) NOPASSWD: /usr/local/bin/deploy-app """.
set -euo pipefail
user="$1"
echo "== id";           id "$user"
echo "== home";         stat -c '%A %U:%G %n' "/home/$user"
echo "== keys";         cat "/home/$user/.ssh/authorized_keys" 2>/dev/null | awk '{print $1, substr($2, 1, 16) "...", $3}'
echo "== sudo -l";      sudo -l -U "$user" | sed -n '/may run/,$p'
echo "== data";         ls -la "/home/$user/data" 2>/dev/null || echo "no ~/data yet (created by the first deploy)"
echo "== container";    docker ps --filter "name=^app-${user}$" --format '{{.Names}}  {{.Status}}  {{.Image}}'
