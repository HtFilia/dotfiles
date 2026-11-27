#!/usr/bin/env bash
# The Claude Code modify_ script keeps what Claude Code wrote, lets the
# dotfiles win over it, and lets ~/.claude/settings.machine.json win over the
# dotfiles, its lists added to theirs. Needs chezmoi, node and jq; uses a
# throwaway HOME.
# "$defaults" below is a literal entry of Claude Code's auto-mode lists.
# shellcheck disable=SC2016
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
failures=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    printf 'ok - %s\n' "$label"
  else
    printf 'FAIL - %s: expected %q, got %q\n' "$label" "$expected" "$actual"
    failures=$((failures + 1))
  fi
}

home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.claude"
deployed="$home/.claude/settings.json"
machine="$home/.claude/settings.machine.json"
chezmoi --source "$root" execute-template \
  <"$root/home/dot_claude/modify_settings.json.tmpl" >"$home/settings.sh"
# merge < deployed file: what chezmoi would write.
merge() { HOME="$home" sh "$home/settings.sh"; }

merge </dev/null >"$deployed"
check 'a new machine gets the dotfiles settings' true \
  "$(jq '.permissions.deny | index("Bash(sudo *)") != null' "$deployed")"

# Claude Code writes keys of its own and drops a rule the dotfiles set.
jq '.model = "opus" | .modelSettings = {"some-model": {"effortLevel": "high"}}
  | .permissions.deny = ["Bash(other *)"]' "$deployed" >"$home/edited.json"
merge <"$home/edited.json" >"$deployed"
check 'keys written by Claude Code stay' 'opus|high' \
  "$(jq -r '"\(.model)|\(.modelSettings["some-model"].effortLevel)"' "$deployed")"
check 'the dotfiles win over Claude Code for their keys' 'true|false' \
  "$(jq -r '.permissions.deny | "\(index("Bash(sudo *)") != null)|\(index("Bash(other *)") != null)"' "$deployed")"

printf '%s\n' '{"permissions": {"deny": ["Read(//data/**)"]}, "model": "sonnet",
  "autoMode": {"environment": ["$defaults", "first briefing"]}}' >"$machine"
merge <"$deployed" >"$home/out.json"
check 'the machine file wins over the dotfiles' sonnet "$(jq -r .model "$home/out.json")"
check 'machine lists are added to the dotfiles lists' 'true|true' \
  "$(jq -r '.permissions.deny | "\(index("Bash(sudo *)") != null)|\(index("Read(//data/**)") != null)"' "$home/out.json")"

# A list only the machine file sets replaces the deployed one, so a stale
# entry goes away.
printf '%s\n' '{"autoMode": {"environment": ["$defaults", "second briefing"]}}' >"$machine"
merge <"$home/out.json" >"$home/out2.json"
check 'a machine list replaces the deployed list' '$defaults|second briefing' \
  "$(jq -r '.autoMode.environment | join("|")' "$home/out2.json")"
check 'a second apply changes nothing' "$(cat "$home/out2.json")" "$(merge <"$home/out2.json")"
check 'the deployed key order is kept' "$(jq -c keys_unsorted "$deployed")" \
  "$(jq -c --argjson n "$(jq length "$deployed")" 'keys_unsorted[:$n]' "$home/out2.json")"
((failures == 0))
