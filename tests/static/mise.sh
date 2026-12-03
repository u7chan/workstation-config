#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2088
# Docs are grepped with literal paths and command lines, so quoted `~` and `$`
# must stay unexpanded.
set -euo pipefail
ROOT_DIR="${ROOT_DIR:?ROOT_DIR must be exported by tests/static.sh}"

case "${1:-}" in
  config)
    mise_config="$ROOT_DIR/provisioning/mise/config.toml"
    mise_lock="$ROOT_DIR/provisioning/mise/mise.lock"
    grep -q '^node = "26"' "$mise_config"
    grep -q '^herdr = "latest"' "$mise_config"
    grep -q '^ripgrep = "latest"' "$mise_config"
    grep -q '^shellcheck = "latest"' "$mise_config"
    command -v rg >/dev/null
    rg --version >/dev/null
    grep -Fq '"npm:@playwright/cli" = "latest"' "$mise_config"
    grep -Fq 'backend = "npm:@playwright/cli"' "$mise_lock"
    test -s "$mise_lock"
    grep -q '^neovim = "0.12"' "$mise_config"
    grep -q '^lazygit = "latest"' "$mise_config"
    grep -q '^lazydocker = "latest"' "$mise_config"
    if grep -q '^hunk' "$mise_config" || grep -Fq 'modem-dev/hunk' "$mise_lock"; then
      printf 'Hunk is retired; mise must not provision it.\n' >&2
      exit 1
    fi
    grep -Fq 'backend = "aqua:jesseduffield/lazygit"' "$mise_lock"
    grep -Fq 'backend = "aqua:jesseduffield/lazydocker"' "$mise_lock"
    grep -Fq 'backend = "aqua:koalaman/shellcheck"' "$mise_lock"
    grep -q '^yazi = "latest"' "$mise_config"
    test ! -e "$ROOT_DIR/mise/config.toml"
    test ! -e "$ROOT_DIR/mise/mise.lock"
    ;;
  ansible-base)
    grep -Fq 'src: "{{ playbook_dir }}/../provisioning/mise/config.toml"' \
      "$ROOT_DIR/ansible/roles/base/tasks/toolchain.yml"
    grep -Fq 'src: "{{ playbook_dir }}/../provisioning/mise/mise.lock"' \
      "$ROOT_DIR/ansible/roles/base/tasks/toolchain.yml"
    if grep -R -Eiq 'apt(-get)?.*(install.*)?neovim|^[[:space:]]*-[[:space:]]*neovim$' \
      "$ROOT_DIR/ansible" "$ROOT_DIR/bootstrap"; then
      printf 'Neovim must not be managed by APT.\n' >&2
      exit 1
    fi
    test -f "$ROOT_DIR/home/dot_config/nvim/init.lua"
    test -f "$ROOT_DIR/home/dot_config/nvim/lazy-lock.json"
    ;;
  yazi)
    test -f "$ROOT_DIR/home/dot_config/yazi/yazi.toml"
    test -f "$ROOT_DIR/home/dot_config/yazi/package.toml"
    test -f "$ROOT_DIR/home/dot_config/yazi/.gitignore"
    if find "$ROOT_DIR/home/dot_config/yazi" -mindepth 1 \( \
      -type d \( -name plugins -o -name flavors -o -name cache -o -name history -o -name preview -o -name state \) -o \
      -type f -name '*.log' \
    \) | grep -q .; then
      printf 'Yazi package bodies and runtime data must not be managed by chezmoi.\n' >&2
      exit 1
    fi
    ;;
  base-role-order)
    grep -Fq 'Trust mise global configuration' "$ROOT_DIR/ansible/roles/base/tasks/toolchain.yml"
    grep -Fq 'Install locked mise tools before personal role tasks' \
      "$ROOT_DIR/ansible/roles/base/tasks/mise_tools.yml"
    grep -Fq '{{ ansible_facts['\''user_dir'\''] }}/.local/share/mise/shims:{{' \
      "$ROOT_DIR/ansible/roles/base/vars/main.yml"
    grep -Fq '{{ ansible_facts['\''user_dir'\''] }}/.local/share/mise/shims:{{' \
      "$ROOT_DIR/ansible/roles/personal/vars/main.yml"
    ;;
  gh)
    grep -q '^gh = "latest"' "$ROOT_DIR/provisioning/mise/config.toml"
    ;;
  playwright)
    # playwright-cliの既定channelはシステムChrome。このワークステーションは
    # Chromium for Testingだけをprovisionするため、既定browserをchromiumへ
    # 寄せるグローバル設定をchezmoiで配布する。
    playwright_config="$ROOT_DIR/home/dot_playwright/cli.config.json"
    test -f "$playwright_config"
    jq -e '.browser.browserName == "chromium"' "$playwright_config" >/dev/null
    jq -e '.browser.launchOptions.channel == "chrome-for-testing"' "$playwright_config" >/dev/null
    grep -Fq '~/.playwright/cli.config.json' "$ROOT_DIR/docs/cli-tools.md"
    grep -Fq '~/.playwright/cli.config.json' "$ROOT_DIR/docs/workstation.md"
    grep -Fq '~/.playwright/cli.config.json' "$ROOT_DIR/home/README.md"
    # The recovery path must apply only the managed file: `./bootstrap`
    # applies a whole profile, including the personal git config.
    grep -Fq 'chezmoi apply --source "$PWD/home" --no-tty --force ~/.playwright/cli.config.json' \
      "$ROOT_DIR/docs/cli-tools.md"
    # The smoke must keep covering the bare `open` path, which only works with
    # the global config above, and must keep it isolated from project configs.
    grep -Fq 'run_plain open about:blank' "$ROOT_DIR/tests/playwright-cli-smoke.sh"
    grep -Fq 'plain_dir="$(mktemp -d' "$ROOT_DIR/tests/playwright-cli-smoke.sh"
    ;;
  *)
    printf 'Usage: %s <stage: config|ansible-base|yazi|base-role-order|gh|playwright>\n' "$0" >&2
    exit 2
    ;;
esac
