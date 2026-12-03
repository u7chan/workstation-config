#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="${ROOT_DIR:?ROOT_DIR must be exported by tests/static.sh}"

case "${1:-}" in
  settings)
    test -f "$ROOT_DIR/antigravity/settings.json"
    test -x "$ROOT_DIR/scripts/merge-antigravity-settings"
    test -x "$ROOT_DIR/tests/antigravity-settings-smoke.sh"
    grep -Fq 'scripts/merge-antigravity-settings' "$ROOT_DIR/bootstrap"
    ;;
  syntax)
    bash -n "$ROOT_DIR/scripts/merge-antigravity-settings"
    ;;
  *)
    printf 'Usage: %s <stage: settings|syntax>\n' "$0" >&2
    exit 2
    ;;
esac
