#!/usr/bin/env bash
# Claude Code's status line (home/dot_claude/executable_statusline.sh): the
# two lines it prints for a few sessions, colours stripped. Needs jq and git.
# The expected lines hold literal prices such as '$4.82'.
# shellcheck disable=SC2016
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$root/home/dot_claude/executable_statusline.sh"
now=1800000000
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
# raw JSON [COLUMNS]: the status line for that session at the test's clock, in
# a pane of that width (unknown width without it).
raw() { env -u COLUMNS ${2:+COLUMNS="$2"} CLAUDE_STATUSLINE_NOW="$now" bash "$script" <<<"$1"; }
# line JSON [COLUMNS]: the same without colour codes.
line() { raw "$@" | sed 's/\x1b\[[0-9;]*m//g'; }

check 'a named session at xhigh' $'Opus 5.5 · ▰▰▰▰▰ xhigh  │  harness audit\n$4.82' \
  "$(line '{"model":{"display_name":"Opus 5.5"},"effort":{"level":"xhigh"},"session_name":"harness audit","workspace":{"project_dir":"/home/u/lab"},"cost":{"total_cost_usd":4.8213}}')"
check 'an unnamed session shows its folder' $'Sonnet 5.5 · ▰▰▰▰▰ medium  │  find\n$0.37' \
  "$(line '{"model":{"display_name":"Sonnet 5.5"},"effort":{"level":"medium"},"workspace":{"project_dir":"/home/u/apps/find"},"cost":{"total_cost_usd":0.37}}')"
check 'no effort, no folder: model and cost only' $'claude-haiku\n$0.00' "$(line '{"model":{"id":"claude-haiku"}}')"
check 'a long session name is cut at 24 characters' 'Opus 5.5  │  a very long session tit…' \
  "$(line '{"model":{"display_name":"Opus 5.5"},"session_name":"a very long session title that goes on"}' | head -n 1)"

# 72 minutes in: limits at 31% (resets in 2h10) and 18%, both behind the clock.
calm='{"model":{"display_name":"Fable 5.2"},"effort":{"level":"high"},"session_name":"status line redesign",
  "cost":{"total_cost_usd":4.21,"total_duration_ms":4320000,"total_lines_added":412,"total_lines_removed":87},
  "context_window":{"used_percentage":42.3,"total_input_tokens":184200},
  "rate_limits":{"five_hour":{"used_percentage":31,"resets_at":'"$((now + 7800))"'},
                 "seven_day":{"used_percentage":18.2,"resets_at":'"$((now + 420000))"'}},
  "prompt_cache":{"hit_ratio":0.91}}'
check 'a full session: activity above, context, limits, burn rate and cache below' \
  $'Fable 5.2 · ▰▰▰▰▰ high  │  status line redesign  │  +412 −87  │  1h12\nctx ━━━───── 42% · 184k  │  5h ━━────── 31% ↻ 2h10  │  7d ━──── 18%  │  $4.21 · $3.51/h  │  cache 91%' \
  "$(line "$calm")"
check 'an 80-column pane leaves out the weekly limit and the cache' \
  $'Fable 5.2 · ▰▰▰▰▰ high  │  status line redesign  │  +412 −87  │  1h12\nctx ━━━───── 42% · 184k  │  5h ━━────── 31% ↻ 2h10  │  $4.21 · $3.51/h' \
  "$(line "$calm" 80)"

# 82% used with 1h40 left: at that pace the limit runs out in 43 minutes.
hot='{"model":{"display_name":"Fable 5.2"},"cost":{"total_cost_usd":18.4,"total_duration_ms":120000},
  "context_window":{"used_percentage":87,"total_input_tokens":1430000},
  "rate_limits":{"five_hour":{"used_percentage":82,"resets_at":'"$((now + 6000))"'}}}'
check 'a limit about to run out says when; no burn rate in the first five minutes' \
  $'Fable 5.2  │  2m\nctx ━━━━━━━─ 87% · 1.4M  │  5h ━━━━━━━─ 82% ↻ 1h40 · full in 43m  │  $18.40' "$(line "$hot")"

# 40% used one hour into the window: ahead of the clock, but 1h30 from full.
ahead='{"rate_limits":{"five_hour":{"used_percentage":40,"resets_at":'"$((now + 14400))"'}}}'
check 'a limit ahead of the clock, more than an hour from full, only changes colour' \
  $'?\n5h ━━━───── 40% ↻ 4h00  │  $0.00' "$(line "$ahead")"
check 'that limit is rose, not the teal of 40%' '3 0' \
  "$(raw "$ahead" | grep -o '38;2;217;160;160m━*' | tr -cd '━' | wc -m) $(raw "$ahead" | grep -c '38;2;134;184;180m━' || true)"

# A clone one commit ahead of its origin, with one untracked file.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
commit() { git -C "$1" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m "$2"; }
git init -q -b trunk "$work/origin"
commit "$work/origin" first
git clone -q "$work/origin" "$work/clone"
commit "$work/clone" second
touch "$work/clone/untracked"
check 'the branch with its changed files and commits ahead' 'Opus 5.5  │  clone  │  trunk ●1 ↑1' \
  "$(line '{"model":{"display_name":"Opus 5.5"},"workspace":{"project_dir":"'"$work/clone"'","current_dir":"'"$work/clone"'"}}' | head -n 1)"
check 'no branch outside a repository' 'Opus 5.5  │  origin' \
  "$(line '{"model":{"display_name":"Opus 5.5"},"workspace":{"project_dir":"'"$work/origin"'","current_dir":"'"$work"'"}}' | head -n 1)"

# The meter lights one cell per level: count the cells in the lit colours.
lit() { raw "{\"effort\":{\"level\":\"$1\"}}" | grep -o '38;2;[0-9;]*m▰' | grep -cv '38;2;61;57;54m'; }
check 'the meter lights 1 to 5 cells from low to max' '1 2 3 4 5' "$(lit low) $(lit medium) $(lit high) $(lit xhigh) $(lit max)"
((failures == 0))
