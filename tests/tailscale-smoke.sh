#!/usr/bin/env bash
set -euo pipefail

if [[ $(id -u) -eq 0 ]]; then
  printf 'Run this smoke test as the configured regular user.\n' >&2
  exit 1
fi

command -v tailscale >/dev/null
tailscale version >/dev/null

systemctl is-enabled --quiet tailscaled.service
systemctl is-active --quiet tailscaled.service

# Joining the tailnet is a manual step (docs/workstation.md), so a node that has
# not logged in yet is reported but does not fail the provisioning check.
backend_state=$(tailscale status --json | jq -r '.BackendState')
if [[ $backend_state != Running ]]; then
  printf 'note: Tailscale is installed but not connected (BackendState=%s).\n' "$backend_state" >&2
  printf 'note: join the tailnet once with: sudo tailscale up --ssh --hostname=NODE_NAME --accept-dns=false\n' >&2
  printf 'note: replace NODE_NAME with the name for this WSL node.\n' >&2
fi

printf 'Tailscale smoke checks passed.\n'
