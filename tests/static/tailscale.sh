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

    # The role is personal-only and switchable: both conditions must be live items
    # of the `when:` list on the tailscale role entry itself, not on a neighbouring
    # role. Comment lines are dropped first and the items are matched as whole
    # lines, so a commented-out condition does not satisfy the check.
    role_when=$(awk '
      {
        indent = match($0, /[^ ]/) - 1
        if (indent < 0) next
        is_comment = ($0 ~ /^ *#/)
        if (indent <= 4 && !is_comment) { in_tailscale = ($0 == "    - role: tailscale"); next }
        if (in_tailscale && !is_comment) print
      }
    ' "$playbook")
    printf '%s\n' "$role_when" | grep -Eq '^      when:$'
    printf '%s\n' "$role_when" | grep -Eq '^        - workstation_profile == "personal"$'
    printf '%s\n' "$role_when" | grep -Eq '^        - personal_tailscale_enabled \| bool$'

    # Keep the keyring path and the repository line identical to Tailscale's own
    # setup. A second entry for the same source with a different Signed-By (for
    # example another keyring path or an extra arch option) makes APT fail to read
    # its sources on a workstation that already followed the official instructions.
    grep -Fxq 'tailscale_apt_keyring: "/usr/share/keyrings/tailscale-archive-keyring.gpg"' "$vars_file"
    tailscale_repository=$(awk '
      /^tailscale_apt_repository:/ { in_repo = 1; next }
      in_repo && /^[^ ]/ { in_repo = 0 }
      in_repo { print }
    ' "$vars_file")
    printf '%s\n' "$tailscale_repository" | grep -Fq 'deb [signed-by={{ tailscale_apt_keyring }}]'
    if printf '%s\n' "$tailscale_repository" | grep -Fq 'arch='; then
      printf 'The Tailscale APT repository line must not add options beyond signed-by.\n' >&2
      exit 1
    fi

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
    grep -Fq 'sudo tailscale up --ssh --hostname=NODE_NAME --accept-dns=false' "$workstation_doc"
    grep -Fq 'NODE_NAME' "$ROOT_DIR/tests/tailscale-smoke.sh"
    grep -Fq 'personal_tailscale_enabled=false' "$workstation_doc"
    grep -Fq './tests/tailscale-smoke.sh' "$workstation_doc"
    grep -Fq '[workstation.md](workstation.md) の「Tailscale（personal限定）」' "$ROOT_DIR/docs/roles-boundary.md"
    ;;
  *)
    printf 'Usage: %s <stage: tailscale>\n' "$0" >&2
    exit 2
    ;;
esac
