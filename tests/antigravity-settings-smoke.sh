#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT_DIR
readonly BOOTSTRAP="$ROOT_DIR/bootstrap"
readonly MERGE_SCRIPT="$ROOT_DIR/scripts/merge-antigravity-settings"
readonly FRAGMENT="$ROOT_DIR/antigravity/settings.json"
readonly SETTINGS_REL=".gemini/antigravity-cli/settings.json"

line_number() {
  grep -n -m1 -F -- "$1" "$2" | cut -d: -f1
}

chezmoi_line="$(line_number 'chezmoi" apply --source' "$BOOTSTRAP")"
gate_line="$(line_number 'if [[ $ANTIGRAVITY_SELECTED == true ]]; then' "$BOOTSTRAP")"
merge_line="$(line_number '"$ROOT_DIR/scripts/merge-antigravity-settings"' "$BOOTSTRAP")"
trust_line="$(line_number 'Trusting mise configuration' "$BOOTSTRAP")"
[[ $chezmoi_line -lt $gate_line && $gate_line -lt $merge_line && \
  $merge_line -lt $trust_line ]] || {
  printf 'Antigravity settings merge must be gated after chezmoi and before mise trust.\n' >&2
  exit 1
}
# The initial value plus the two resets under WORKSTATION_PERSONAL_AI_TOOLS (empty list, subset).
[[ $(grep -Fc 'ANTIGRAVITY_SELECTED=false' "$BOOTSTRAP") -eq 3 ]]
grep -Fq '[[ $PROFILE == "personal" ]] && ANTIGRAVITY_SELECTED=true' "$BOOTSTRAP"
grep -Fq 'if [[ $ai_tool == "antigravity" ]]; then' "$BOOTSTRAP"

# The fragment owns permissions.allow and nothing else.
jq -e '
  type == "object"
  and (keys == ["permissions"])
  and (.permissions | keys == ["allow"])
  and (.permissions.allow | type == "array" and length > 0 and all(type == "string"))
' "$FRAGMENT" >/dev/null

# The allow rules must stay free of a user name and limited to the harness
# skills' scripts. Antigravity matches a regex rule per whitespace-separated
# token against the whole token, which is what the anchored ^(...)$ mirrors.
mapfile -t rules < <(jq -r '.permissions.allow[]' "$FRAGMENT")
[[ ${#rules[@]} -eq 2 ]]
direct_re="${rules[0]#command(regex:}"
direct_re="${direct_re%)}"
bash_re="${rules[1]#command(regex:}"
bash_re="${bash_re%)}"
[[ ${rules[0]} == "command(regex:$direct_re)" && ${rules[1]} == "command(regex:$bash_re)" ]]
[[ $bash_re == "bash $direct_re" ]]
if [[ ${rules[*]} == *"$(id -un)"* ]]; then
  printf 'The allow rules must not embed the current user name.\n' >&2
  exit 1
fi

assert_match() {
  local pattern=$1 text=$2
  [[ $text =~ ^($pattern)$ ]] || {
    printf 'Expected a match: %s\n' "$text" >&2
    exit 1
  }
}
assert_no_match() {
  local pattern=$1 text=$2
  if [[ $text =~ ^($pattern)$ ]]; then
    printf 'Expected no match: %s\n' "$text" >&2
    exit 1
  fi
}

for allowed in \
  /home/alice/.agents/skills/gh/scripts/gh.sh \
  /home/bob/.claude/skills/herdr/scripts/child-return-result.sh \
  /home/alice/.agents/skills/playwright/scripts/pw.sh \
  /home/alice/.agents/skills/review/scripts/validate-review-payload.sh; do
  assert_match "$direct_re" "$allowed"
  assert_match "$bash_re" "bash $allowed"
  assert_no_match "$direct_re" "bash $allowed"
done
for denied in \
  /home/alice/.agents/skills/kabeuchi/scripts/helper.sh \
  /tmp/x/.agents/skills/gh/scripts/gh.sh \
  /home/alice/nested/.agents/skills/gh/scripts/gh.sh \
  /home/alice/.agents/skills/gh/scripts/sub/gh.sh \
  /home/alice/.agents/skills/gh/scripts/gh.py \
  /home/alice/Xagents/skills/gh/scripts/gh.sh \
  /home/alice/.agents/skills/gh/scripts/ghXsh; do
  assert_no_match "$direct_re" "$denied"
  assert_no_match "$bash_re" "bash $denied"
done
assert_no_match "$bash_re" 'sh /home/alice/.agents/skills/gh/scripts/gh.sh'
assert_no_match "$bash_re" 'bash -c /home/alice/.agents/skills/gh/scripts/gh.sh'

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

make_fixture() {
  local name=$1
  fixture_root="$test_dir/$name/repo"
  fixture_home="$test_dir/$name/home"
  mkdir -p "$fixture_root/antigravity" "$fixture_root/scripts" "$fixture_home"
  cp "$MERGE_SCRIPT" "$fixture_root/scripts/merge-antigravity-settings"
  cp "$FRAGMENT" "$fixture_root/antigravity/settings.json"
  chmod 0755 "$fixture_root/scripts/merge-antigravity-settings"
  fixture_settings="$fixture_home/$SETTINGS_REL"
}

run_merge() {
  HOME="$fixture_home" "$fixture_root/scripts/merge-antigravity-settings"
}

no_temporary_files() {
  [[ -z $(find "$(dirname -- "$fixture_settings")" -maxdepth 1 -name '.settings.json.tmp.*' -print -quit) ]]
}

make_fixture existing
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' '{"model":"Gemini 4 Neon (High)","trustedWorkspaces":["/work/a"],"permissions":{"allow":["command(git push)","read_file(/stale)"],"deny":["command(sudo)"]},"unmanaged":{"keep":true}}' \
  >"$fixture_settings"
chmod 0640 "$fixture_settings"
run_merge
jq -e --slurpfile fragment "$FRAGMENT" '
  .permissions.allow == $fragment[0].permissions.allow
  and .permissions.deny == ["command(sudo)"]
  and ((.permissions | keys | sort) == ["allow", "deny"])
  and .model == "Gemini 4 Neon (High)"
  and .trustedWorkspaces == ["/work/a"]
  and .unmanaged.keep == true
' "$fixture_settings" >/dev/null
[[ $(stat -c '%a' "$fixture_settings") == 640 ]]
cp "$fixture_settings" "$fixture_home/settings.first"
run_merge
cmp "$fixture_home/settings.first" "$fixture_settings"
no_temporary_files

make_fixture fresh
run_merge
jq -e --slurpfile fragment "$FRAGMENT" '
  . == $fragment[0]
' "$fixture_settings" >/dev/null
[[ $(stat -c '%a' "$fixture_settings") == 600 ]]
[[ $(stat -c '%a' "$(dirname -- "$fixture_settings")") == 700 ]]

make_fixture missing-managed-path
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' '{"keep":true}' >"$fixture_settings"
cp "$fixture_settings" "$fixture_home/settings.before"
printf '%s\n' '{"permissions":{}}' >"$fixture_root/antigravity/settings.json"
if run_merge >/dev/null 2>&1; then
  printf 'Fragment without every managed path was accepted.\n' >&2
  exit 1
fi
cmp "$fixture_home/settings.before" "$fixture_settings"
no_temporary_files

for bad_allow in '"command(git)"' '[1]' '[["command(git)"]]' '{}'; do
  make_fixture "bad-allow"
  mkdir -p "$(dirname -- "$fixture_settings")"
  printf '%s\n' '{"keep":true}' >"$fixture_settings"
  cp "$fixture_settings" "$fixture_home/settings.before"
  printf '{"permissions":{"allow":%s}}\n' "$bad_allow" >"$fixture_root/antigravity/settings.json"
  if run_merge >/dev/null 2>&1; then
    printf 'permissions.allow that is not an array of strings was accepted: %s\n' "$bad_allow" >&2
    exit 1
  fi
  cmp "$fixture_home/settings.before" "$fixture_settings"
  no_temporary_files
  rm -rf "$test_dir/bad-allow"
done

for multi_document in '{"a":1}\n{"b":2}\n' '[]\n{"a":1}\n'; do
  make_fixture multi-document-existing
  mkdir -p "$(dirname -- "$fixture_settings")"
  printf '%b' "$multi_document" >"$fixture_settings"
  cp "$fixture_settings" "$fixture_home/settings.before"
  if run_merge >/dev/null 2>&1; then
    printf 'Existing settings holding several JSON documents were accepted.\n' >&2
    exit 1
  fi
  cmp "$fixture_home/settings.before" "$fixture_settings"
  no_temporary_files
  rm -rf "$test_dir/multi-document-existing"
done

make_fixture multi-document-fragment
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' '{"keep":true}' >"$fixture_settings"
cp "$fixture_settings" "$fixture_home/settings.before"
printf '{"permissions":{"allow":["command(git)"]}}\n{"permissions":{"allow":["command(rm)"]}}\n' \
  >"$fixture_root/antigravity/settings.json"
if run_merge >/dev/null 2>&1; then
  printf 'A settings fragment holding several JSON documents was accepted.\n' >&2
  exit 1
fi
cmp "$fixture_home/settings.before" "$fixture_settings"
no_temporary_files

make_fixture invalid-fragment
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' '{"keep":true}' >"$fixture_settings"
cp "$fixture_settings" "$fixture_home/settings.before"
printf '%s\n' '{"permissions":' >"$fixture_root/antigravity/settings.json"
if run_merge >/dev/null 2>&1; then
  printf 'Invalid settings fragment was accepted.\n' >&2
  exit 1
fi
cmp "$fixture_home/settings.before" "$fixture_settings"
no_temporary_files

make_fixture nonobject-fragment
printf '%s\n' '[]' >"$fixture_root/antigravity/settings.json"
if run_merge >/dev/null 2>&1; then
  printf 'Non-object settings fragment was accepted.\n' >&2
  exit 1
fi
[[ ! -e $fixture_settings ]]

make_fixture invalid-existing
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' 'not-json' >"$fixture_settings"
if run_merge >/dev/null 2>&1; then
  printf 'Invalid existing settings were accepted.\n' >&2
  exit 1
fi
grep -Fqx 'not-json' "$fixture_settings"

make_fixture nonobject-existing
mkdir -p "$(dirname -- "$fixture_settings")"
printf '%s\n' '[]' >"$fixture_settings"
if run_merge >/dev/null 2>&1; then
  printf 'Non-object existing settings were accepted.\n' >&2
  exit 1
fi
grep -Fqx '[]' "$fixture_settings"

printf 'Antigravity settings smoke checks passed.\n'
