#!/usr/bin/env bash
# Claude Code's status line in the Dusk palette ("Ledger" from the lookbook),
# two lines in the Starship prompt's separators:
#   model · effort meter and level │ session │ branch ●changed ↑ahead ↓behind │ +added −removed │ duration
#   ctx meter, % and tokens │ 5h meter, %, ↻ time to reset │ 7d meter and % │ cost · $/h │ cache hits
# Until the session has a name (/rename, or the title Claude Code gives it),
# the project folder stands in, dimmed. The cost is Claude Code's estimate at
# API prices. Context and limits warm from teal to red as they fill; a limit
# on course to run out before it resets turns rose, and red with "full in …"
# for the 5-hour one once that is under an hour away. When a line is wider
# than the pane, its least important segments are left out.
# Claude Code pipes the session as JSON on stdin, gives the pane's width in
# COLUMNS and shows what this prints.
set -euo pipefail
# UTF-8 so that ${#text} counts characters, C so that decimals use a point.
export LC_ALL=C.UTF-8

lavender='#AE9FDB' text='#E4DDD6' soft='#C9C0B8' muted='#A39A92' faint='#7C736D'
empty='#3D3936' teal='#86B8B4' green='#8FB39A' sand='#D9B26F' rose='#D9A0A0' red='#E08C8C'

# A line is a list of segments; `put` writes to the one being built, `close`
# ends it and `print_line` joins them.
segment="" segment_width=0
segments=() widths=() priorities=()

# put HEX TEXT [bold]: add TEXT in a 24-bit colour to the current segment.
put() {
  local painted
  [[ -n "$2" ]] || return 0
  printf -v painted '\033[%s38;2;%d;%d;%dm%s\033[0m' "${3:+1;}" "0x${1:1:2}" "0x${1:3:2}" "0x${1:5:2}" "$2"
  segment+="$painted"
  segment_width=$((segment_width + ${#2}))
}

# close PRIORITY: end the current segment. 0 always stays; on a line that is
# too wide the highest number is left out first.
close() {
  if ((segment_width > 0)); then
    segments+=("$segment") widths+=("$segment_width") priorities+=("$1")
  fi
  segment="" segment_width=0
}

# print_line: print the closed segments that fit in $max_width, in order.
print_line() {
  local index total worst line="" separator_width=5
  while :; do
    total=0
    for index in "${!widths[@]}"; do total=$((total + widths[index] + separator_width)); done
    ((total - separator_width > max_width)) || break
    worst=-1
    for index in "${!priorities[@]}"; do
      if ((priorities[index] > 0)) && { ((worst < 0)) || ((priorities[index] >= priorities[worst])); }; then
        worst=$index
      fi
    done
    ((worst >= 0)) || break
    unset "segments[worst]" "widths[worst]" "priorities[worst]"
    segments=("${segments[@]}") widths=("${widths[@]}") priorities=("${priorities[@]}")
  done
  for index in "${!segments[@]}"; do
    if ((index > 0)); then line+=$'\033[38;2;124;115;109m  │  \033[0m'; fi
    line+="${segments[index]}"
  done
  if [[ -n "$line" ]]; then printf '%s\n' "$line"; fi
  segments=() widths=() priorities=()
}

# usage_colour PERCENT: set $colour on the scale shared by context and limits.
usage_colour() {
  if (($1 >= 90)); then
    colour=$red
  elif (($1 >= 75)); then
    colour=$rose
  elif (($1 >= 50)); then
    colour=$sand
  else
    colour=$teal
  fi
}

# meter PERCENT CELLS HEX: a line meter, heavy for the used share.
meter() {
  local filled=$((($1 * $2 + 50) / 100)) cell bar="" track=""
  if (($1 > 0 && filled == 0)); then filled=1; fi
  for ((cell = 0; cell < $2; cell++)); do
    if ((cell < filled)); then bar+='━'; else track+='─'; fi
  done
  put "$3" "$bar"
  put "$faint" "$track"
}

# span SECONDS: set $spanned to "44m" under an hour, "2h10" from there.
span() {
  local minutes=$(($1 / 60))
  if ((minutes < 60)); then
    spanned="$((minutes > 0 ? minutes : 1))m"
  else
    printf -v spanned '%dh%02d' $((minutes / 60)) $((minutes % 60))
  fi
}

# compact NUMBER: set $compacted to 950, 184k or 1.4M.
compact() {
  if (($1 >= 1000000)); then
    printf -v compacted '%d.%dM' $(($1 / 1000000)) $((($1 % 1000000) / 100000))
  elif (($1 >= 1000)); then
    compacted="$((($1 + 500) / 1000))k"
  else
    compacted="$1"
  fi
}

# limit LABEL PERCENT RESETS_AT WINDOW_SECONDS CELLS [detail]: a rate limit's
# meter and share; with detail, also the time to its reset and, when it would
# run out first, how soon.
# The projection assumes the window opened WINDOW_SECONDS before RESETS_AT and
# that use goes on at the window's average pace so far. Under 10% used it says
# nothing: a few minutes of data would swing it too much.
limit() {
  local label="$1" used="$2" resets="$3" window="$4" cells="$5" detail="${6:-}"
  local remaining=0 elapsed runs_out=-1
  usage_colour "$used"
  if [[ -n "$resets" ]]; then remaining=$((resets - now)); fi
  elapsed=$((window - remaining))
  if ((remaining > 0 && elapsed > 0 && used >= 10 && used < 100)); then
    runs_out=$(((100 - used) * elapsed / used))
    if ((runs_out >= remaining)); then
      runs_out=-1
    elif ((runs_out < 3600)); then
      colour=$red
    elif ((used < 75)); then
      colour=$rose
    fi
  fi
  put "$muted" "$label "
  meter "$used" "$cells" "$colour"
  put "$colour" " $used%"
  if [[ -n "$detail" ]] && ((remaining > 0)); then
    span "$remaining"
    put "$muted" " ↻ $spanned"
    if ((runs_out >= 0 && runs_out < 3600)); then
      span "$runs_out"
      put "$faint" ' · '
      put "$red" "full in $spanned"
    fi
  fi
}

# Fields joined by the unit separator, since empty fields must survive. An
# absent number arrives empty and its segment is left out.
IFS=$'\x1f' read -r model effort name folder directory cost burn seconds added removed \
  context tokens five_hour five_hour_resets seven_day seven_day_resets cache < <(jq -r '
  def whole: if . == null then "" else (round | tostring) end;
  [
    (.model.display_name // .model.id // "?"),
    (.effort.level // ""),
    (.session_name // ""),
    ((.workspace.project_dir // .cwd // "") | split("/") | last),
    (.workspace.current_dir // .cwd // ""),
    (.cost.total_cost_usd // 0 | tostring),
    # Dollars per hour, once five minutes have made the average meaningful.
    (if (.cost.total_duration_ms // 0) >= 300000
     then (.cost.total_cost_usd // 0) * 3600000 / .cost.total_duration_ms | tostring
     else "" end),
    ((.cost.total_duration_ms // 0) / 1000 | floor | tostring),
    (.cost.total_lines_added // 0 | whole),
    (.cost.total_lines_removed // 0 | whole),
    (.context_window.used_percentage | whole),
    (.context_window.total_input_tokens // 0 | whole),
    (.rate_limits.five_hour.used_percentage | whole),
    (.rate_limits.five_hour.resets_at | whole),
    (.rate_limits.seven_day.used_percentage | whole),
    (.rate_limits.seven_day.resets_at | whole),
    (.prompt_cache.hit_ratio | if . == null then "" else (. * 100 | round | tostring) end)
  ] | join("\u001f")')

# The tests set the clock.
now="${CLAUDE_STATUSLINE_NOW:-$EPOCHSECONDS}"
max_width=10000
if [[ "${COLUMNS:-}" =~ ^[0-9]+$ ]] && ((COLUMNS > 4)); then
  # Claude Code cuts a line that comes closer than four columns to the edge.
  max_width=$((COLUMNS - 4))
fi

# Line 1: who is working, and where.
case "$effort" in
  low) level=1 ;;
  medium) level=2 ;;
  high) level=3 ;;
  xhigh) level=4 ;;
  max) level=5 ;;
  *) level=0 ;;
esac
put "$lavender" "$model" bold
if ((level > 0)); then
  cells=("$teal" "$sand" "$sand" "$rose" "$red")
  put "$faint" ' · '
  for cell in 0 1 2 3 4; do
    if ((cell < level)); then put "${cells[cell]}" ▰; else put "$empty" ▰; fi
  done
  put "$muted" " $effort"
fi
close 0

if ((${#name} > 24)); then name="${name:0:23}…"; fi
if [[ -n "$name" ]]; then put "$text" "$name"; else put "$faint" "$folder"; fi
close 0

if [[ -n "$directory" ]]; then
  branch="" commit="" changed=0 ahead=0 behind=0
  # --no-optional-locks: never hold the index lock against Claude Code's own git commands.
  while IFS= read -r entry; do
    case "$entry" in
      '# branch.oid '*) commit="${entry#\# branch.oid }" ;;
      '# branch.head '*) branch="${entry#\# branch.head }" ;;
      '# branch.ab '*)
        read -r _ _ ahead behind <<<"$entry"
        ahead="${ahead#+}" behind="${behind#-}"
        ;;
      '#'*) ;;
      *) changed=$((changed + 1)) ;;
    esac
  done < <(git --no-optional-locks -C "$directory" status --porcelain=v2 --branch 2>/dev/null || true)
  if [[ "$branch" == '(detached)' ]]; then branch="${commit:0:7}"; fi
  if [[ -n "$branch" ]]; then
    state=""
    if ((changed > 0)); then state+=" ●$changed"; fi
    if ((ahead > 0)); then state+=" ↑$ahead"; fi
    if ((behind > 0)); then state+=" ↓$behind"; fi
    put "$teal" "$branch"
    put "$sand" "$state"
    close 1
  fi
fi

if ((added + removed > 0)); then
  put "$green" "+$added"
  put "$red" " −$removed"
  close 3
fi

if ((seconds >= 60)); then
  span "$seconds"
  put "$soft" "$spanned"
  close 4
fi
print_line

# Line 2: what it costs.
if [[ -n "$context" ]]; then
  usage_colour "$context"
  put "$muted" 'ctx '
  meter "$context" 8 "$colour"
  put "$colour" " $context%"
  if ((tokens > 0)); then
    compact "$tokens"
    put "$faint" ' · '
    put "$muted" "$compacted"
  fi
  close 0
fi

if [[ -n "$five_hour" ]]; then
  limit 5h "$five_hour" "$five_hour_resets" 18000 8 detail
  close 1
fi

if [[ -n "$seven_day" ]]; then
  limit 7d "$seven_day" "$seven_day_resets" 604800 5
  close 3
fi

printf -v price '$%.2f' "$cost"
put "$soft" "$price"
if [[ -n "$burn" ]]; then
  printf -v price '$%.2f/h' "$burn"
  put "$faint" ' · '
  put "$muted" "$price"
fi
close 2

if [[ -n "$cache" ]]; then
  put "$muted" "cache $cache%"
  close 4
fi
print_line
