#!/usr/bin/env bash
# Claude Code's status line (home/dot_claude/executable_statusline.sh): the
# text it prints for a few sessions, colours stripped. Needs jq.
# The expected lines hold literal prices such as '$4.82'.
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
# line JSON: the status line for that session, without colour codes.
line() { bash "$root/home/dot_claude/executable_statusline.sh" <<<"$1" | sed 's/\x1b\[[0-9;]*m//g'; }

check 'a named session at xhigh' 'Opus 5.5 · ▰▰▰▰▰ xhigh  │  harness audit  │  $4.82' \
  "$(line '{"model":{"display_name":"Opus 5.5"},"effort":{"level":"xhigh"},"session_name":"harness audit","workspace":{"project_dir":"/home/u/lab"},"cost":{"total_cost_usd":4.8213}}')"
check 'an unnamed session shows its folder' 'Sonnet 5.5 · ▰▰▰▰▰ medium  │  find  │  $0.37' \
  "$(line '{"model":{"display_name":"Sonnet 5.5"},"effort":{"level":"medium"},"workspace":{"project_dir":"/home/u/apps/find"},"cost":{"total_cost_usd":0.37}}')"
check 'no effort, no folder: model and cost only' 'claude-haiku  │  $0.00' "$(line '{"model":{"id":"claude-haiku"}}')"
# The meter lights one cell per level: count the cells in the lit colours.
lit() { bash "$root/home/dot_claude/executable_statusline.sh" <<<"{\"effort\":{\"level\":\"$1\"}}" | grep -o '38;2;[0-9;]*m▰' | grep -cv '38;2;61;57;54m'; }
check 'the meter lights 1 to 5 cells from low to max' '1 2 3 4 5' "$(lit low) $(lit medium) $(lit high) $(lit xhigh) $(lit max)"
((failures == 0))
