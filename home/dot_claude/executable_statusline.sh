#!/usr/bin/env bash
# Claude Code's status line in the Dusk palette ("A with C's meter" from the
# lookbook): model · effort meter and level │ session name │ session cost.
# Until the session has a name (/rename, or the title Claude Code gives it),
# the project folder stands in, dimmed. The cost is Claude Code's estimate at
# API prices. Claude Code pipes the session as JSON on stdin and shows what
# this prints.
set -euo pipefail

lavender='#AE9FDB' text='#E4DDD6' soft='#C9C0B8' muted='#A39A92' faint='#7C736D'
empty='#3D3936' teal='#86B8B4' sand='#D9B26F' rose='#D9A0A0' red='#E08C8C'

# paint HEX TEXT [bold]: TEXT in a 24-bit colour.
paint() {
  printf '\033[%s38;2;%d;%d;%dm%s\033[0m' "${3:+1;}" "0x${1:1:2}" "0x${1:3:2}" "0x${1:5:2}" "$2"
}

# Fields joined by the unit separator, since empty fields must survive.
IFS=$'\x1f' read -r model effort name folder cost < <(jq -r '[
  (.model.display_name // .model.id // "?"),
  (.effort.level // ""),
  (.session_name // ""),
  ((.workspace.project_dir // .cwd // "") | split("/") | last),
  (.cost.total_cost_usd // 0 | tostring)
] | join("\u001f")')

case "$effort" in
  low) level=1 ;;
  medium) level=2 ;;
  high) level=3 ;;
  xhigh) level=4 ;;
  max) level=5 ;;
  *) level=0 ;;
esac

line="$(paint "$lavender" "$model" bold)"
if ((level > 0)); then
  cells=("$teal" "$sand" "$sand" "$rose" "$red")
  meter=""
  for cell in 0 1 2 3 4; do
    if ((cell < level)); then meter+="$(paint "${cells[cell]}" ▰)"; else meter+="$(paint "$empty" ▰)"; fi
  done
  line+="$(paint "$faint" ' · ')$meter $(paint "$muted" "$effort")"
fi
separator="$(paint "$faint" '  │  ')"
if [[ -n "$name" ]]; then
  line+="$separator$(paint "$text" "$name")"
elif [[ -n "$folder" ]]; then
  line+="$separator$(paint "$faint" "$folder")"
fi
line+="$separator$(paint "$soft" "$(LC_ALL=C printf '$%.2f' "$cost")")"
printf '%s\n' "$line"
