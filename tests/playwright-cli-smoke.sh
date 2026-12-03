#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT_DIR

if [[ -n ${MISE:-} ]]; then
  mise_bin="$MISE"
elif [[ -x $HOME/.local/bin/mise ]]; then
  mise_bin="$HOME/.local/bin/mise"
else
  mise_bin="$(command -v mise || true)"
fi
[[ -n $mise_bin ]] || {
  printf 'playwright-cli-smoke: mise is not installed\n' >&2
  exit 1
}

export MISE_CONFIG_DIR="$ROOT_DIR/provisioning/mise"
export MISE_LOCKED=1
playwright_cli_bin="$("$mise_bin" which playwright-cli)"
[[ -x $playwright_cli_bin ]] || {
  printf 'playwright-cli-smoke: mise did not resolve an executable playwright-cli binary: %s\n' "$playwright_cli_bin" >&2
  exit 1
}

[[ $playwright_cli_bin == "$HOME/.local/share/mise/"* ]] || {
  printf 'playwright-cli-smoke: expected mise-managed path, got %s\n' "$playwright_cli_bin" >&2
  exit 1
}

"$playwright_cli_bin" --help >/dev/null

# playwright-cli runs headless unless --headed is supplied. Use a unique
# session so this smoke does not interfere with another CLI session, and do
# not install a browser here: a missing or mismatched revision must fail.
smoke_session="workstation-config-playwright-smoke-$$"
plain_session="$smoke_session-plain"
plain_dir="$(mktemp -d "${TMPDIR:-/tmp}/playwright-cli-smoke.XXXXXX")"
smoke_opened=false
plain_opened=false
cleanup() {
  if [[ $smoke_opened == true ]]; then
    "$playwright_cli_bin" "-s=$smoke_session" close >/dev/null 2>&1 || true
  fi
  if [[ $plain_opened == true ]]; then
    run_plain close >/dev/null 2>&1 || true
  fi
  rm -rf "$plain_dir"
}
trap cleanup EXIT

# playwright-cli loads .playwright/cli.config.json from the current directory,
# so a plain `open` is only evidence for the global config when no project
# config can apply. Run it from a private directory without one, and keep its
# snapshots out of the caller's tree.
run_plain() {
  ( cd "$plain_dir" && "$playwright_cli_bin" "-s=$plain_session" "$@" )
}

"$playwright_cli_bin" "-s=$smoke_session" open about:blank --browser=chromium >/dev/null
smoke_opened=true
"$playwright_cli_bin" "-s=$smoke_session" close >/dev/null
smoke_opened=false

# A plain `open` must reach the same provisioned Chromium. Without
# ~/.playwright/cli.config.json the CLI falls back to the system Chrome
# channel, which this workstation does not install.
if ! run_plain open about:blank >/dev/null 2>&1; then
  printf 'playwright-cli-smoke: a plain open failed; apply %s with chezmoi\n' \
    "$HOME/.playwright/cli.config.json" >&2
  exit 1
fi
plain_opened=true
run_plain close >/dev/null
plain_opened=false
trap - EXIT
rm -rf "$plain_dir"

printf 'playwright-cli smoke checks passed: %s\n' "$("$playwright_cli_bin" --version)"
