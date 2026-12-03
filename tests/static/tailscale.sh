#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="${ROOT_DIR:?ROOT_DIR must be exported by tests/static.sh}"

case "${1:-}" in
  tailscale)
    tailscale_tasks="$ROOT_DIR/ansible/roles/tailscale/tasks/main.yml"
    playbook="$ROOT_DIR/ansible/playbook.yml"
    vars_file="$ROOT_DIR/ansible/vars/main.yml"

    grep -Fq 'pkgs.tailscale.com/stable/ubuntu' "$vars_file"
    grep -Fq -- '- tailscale' "$vars_file"
    grep -Fq 'tailscaled.service' "$tailscale_tasks"

    # The role is personal-only and switchable: both conditions must sit on the
    # tailscale role entry itself, not on a neighbouring role.
    role_block=$(awk '
      /^    - role: / { in_tailscale = ($0 == "    - role: tailscale") }
      in_tailscale { print }
    ' "$playbook")
    printf '%s\n' "$role_block" | grep -Fq 'workstation_profile == "personal"'
    printf '%s\n' "$role_block" | grep -Fq 'personal_tailscale_enabled | bool'

    # base must never touch Tailscale repository, package or service.
    if grep -rqi tailscale "$ROOT_DIR/ansible/roles/base"; then
      printf 'The base role must not reference Tailscale.\n' >&2
      exit 1
    fi

    # Joining the tailnet needs a login or an auth key, so the role must not run
    # any command (and therefore never handles an auth key).
    if grep -Eq 'ansible\.builtin\.(command|shell|raw)' "$tailscale_tasks"; then
      printf 'The tailscale role must not run commands such as tailscale up.\n' >&2
      exit 1
    fi

    grep -Fq 'tailscaled.service' "$ROOT_DIR/tests/tailscale-smoke.sh"
    grep -Fq 'tailscale version' "$ROOT_DIR/tests/tailscale-smoke.sh"
    grep -Fq 'BackendState' "$ROOT_DIR/tests/tailscale-smoke.sh"

    workstation_doc="$ROOT_DIR/docs/workstation.md"
    grep -Fq '## Tailscale（personal限定）' "$workstation_doc"
    grep -Fq '[Tailscale（personal限定）](#tailscalepersonal限定)' "$workstation_doc"
    grep -Fq 'sudo tailscale up --ssh --hostname=<node-name> --accept-dns=false' "$workstation_doc"
    grep -Fq 'personal_tailscale_enabled=false' "$workstation_doc"
    grep -Fq './tests/tailscale-smoke.sh' "$workstation_doc"
    grep -Fq '[workstation.md](workstation.md) の「Tailscale（personal限定）」' "$ROOT_DIR/docs/roles-boundary.md"
    ;;
  *)
    printf 'Usage: %s <stage: tailscale>\n' "$0" >&2
    exit 2
    ;;
esac
