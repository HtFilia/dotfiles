#!/usr/bin/env bash
# Claude Code hook for desktop notifications, run on three events:
# Notification (Claude needs the user: a permission, a question, an idle
# wait), UserPromptSubmit (a turn starts) and Stop (it ends; a quiet
# notification when it took a minute or more). Each session keeps one
# notification and replaces it, so they never pile up.
set -euo pipefail
input=$(cat)
field() { jq -r "$1 // empty" <<<"$input"; }
session=$(field .session_id)
project=$(basename "$(field .cwd)")
state="${XDG_RUNTIME_DIR:-/tmp}/claude-notify"
mkdir -p "$state"

# notify URGENCY ICON BODY [notify-send options...]
notify() {
  local id_file="$state/$session.id"
  local args=(--app-name="Claude Code" --print-id --urgency="$1" --icon="$2")
  if [[ -s "$id_file" ]]; then args+=(--replace-id="$(<"$id_file")"); fi
  notify-send "${args[@]}" "${@:4}" "Claude Code · $project" "$3" >"$id_file" 2>/dev/null || true
}

case "$(field .hook_event_name)" in
  UserPromptSubmit)
    date +%s >"$state/$session.start"
    ;;
  Stop)
    start=$(cat "$state/$session.start" 2>/dev/null || true)
    rm -f "$state/$session.start"
    if [[ -n "$start" ]]; then
      minutes=$((($(date +%s) - start) / 60))
      if ((minutes >= 1)); then
        notify low emblem-ok-symbolic "Done after $minutes min" --hint=boolean:suppress-sound:true
      fi
    fi
    ;;
  Notification)
    case "$(field .notification_type)" in
      auth_success | auth_storage_failure | elicitation_complete | elicitation_response | plugin_notification) ;;
      *) notify normal dialog-question-symbolic "$(field .message)" ;;
    esac
    ;;
esac
