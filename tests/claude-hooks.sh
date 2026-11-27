#!/usr/bin/env bash
# Claude Code hooks (home/dot_claude/hooks): each one gets the JSON Claude
# Code would send and is checked on its exit code and output. gh and
# notify-send are stubs; repositories live in a throwaway directory. Needs
# git, gitleaks, just, jq and python3.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
hooks="$root/home/dot_claude/hooks"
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
# has PATTERN FILE: "yes" when FILE contains PATTERN.
has() { if grep -qF -- "$1" "$2"; then echo yes; else echo no; fi; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" GIT_CONFIG_GLOBAL="$work/gitconfig"
mkdir -p "$HOME/.claude" "$XDG_RUNTIME_DIR" "$work/bin"
git config --global user.name Test
git config --global user.email test@example.invalid
git config --global init.defaultBranch main
printf 'OwnUser/*\n# comment\n' >"$HOME/.claude/push-allowed"

# gh stub: forks are named fork-*, CI conclusions come from $work/ci/<sha>.
cat >"$work/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "repo view") [[ "$3" == */fork-* ]] && fork=true || fork=false
    printf '{"isFork": %s, "defaultBranchRef": {"name": "main"}}\n' "$fork" ;;
  "run list") args="$*"; sha="${args##*--commit }"; sha="${sha%% *}"
    if [[ -f "$CI_DIR/$sha" ]]; then printf '[{"name":"CI","status":"completed","conclusion":"%s"}]\n' "$(<"$CI_DIR/$sha")"; else echo '[]'; fi ;;
esac
EOF
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >>"%s/notified"\necho 7\n' "$work" >"$work/bin/notify-send"
chmod +x "$work/bin/gh" "$work/bin/notify-send"
export PATH="$work/bin:$PATH" CI_DIR="$work/ci"
mkdir -p "$CI_DIR"

# hook NAME COMMAND CWD: run a PreToolUse hook; prints "exit|stdout".
hook() {
  local out status=0
  out="$(jq -n --arg c "$2" --arg d "$3" '{hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' |
    "$hooks/$1" 2>"$work/stderr")" || status=$?
  printf '%s|%s' "$status" "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"${out:-{\}}")"
}

check 'docker is blocked' '2|' "$(hook executable_docker-hint.sh 'cd /tmp && docker ps' /)"
check 'the block names podman' yes "$(has podman "$work/stderr")"
check 'podman pulling a docker.io image passes' '0|' "$(hook executable_docker-hint.sh 'podman pull docker.io/library/debian:13' /)"

repo="$work/repo"
git init -q "$repo"
printf 'check:\n    test -e ok\n' >"$repo/justfile"
touch "$repo/ok"
git -C "$repo" add -A && git -C "$repo" commit -qm init
gate() { hook executable_git-gate.py "$1" "${2:-$repo}"; }

check 'a clean commit passes' '0|' "$(gate 'git add -A && git commit -m "mentions git push in the message"')"
rm "$repo/ok"
check 'a failing just check blocks the commit' '2|' "$(gate 'git commit -am wip')"
check 'the block shows just check' yes "$(has 'just check' "$work/stderr")"
touch "$repo/ok"
# A random token-shaped string made at run time, so the repository holds no
# secret; gitleaks ignores low-entropy ones.
printf 'token = "ghp_%s"\n' "$(head -c 300 /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 36)" >"$repo/settings.py"
check 'a secret in an untracked file blocks the commit' '2|' "$(gate "cd $repo && git add -A && git commit -m add")"
rm "$repo/settings.py"

git -C "$repo" remote add origin https://github.com/OwnUser/project.git
git -C "$repo" switch -qc feature
check 'pushing a branch of an own repository is left to auto mode' '0|' "$(gate 'git push -u origin feature')"
git -C "$repo" remote set-url origin git@github.com:someone/else.git
check 'a push outside push-allowed asks' '0|ask' "$(gate 'git push origin feature')"
git -C "$repo" remote set-url origin https://github.com/OwnUser/fork-project.git
check 'a push to a fork asks' '0|ask' "$(gate 'git push origin feature')"
git -C "$repo" remote set-url origin https://github.com/OwnUser/project.git

mkdir -p "$repo/.github/workflows" && touch "$repo/.github/workflows/ci.yml"
git -C "$repo" add -A && git -C "$repo" commit -qm 'add CI'
sha="$(git -C "$repo" rev-parse HEAD)"
git -C "$repo" switch -q main && git -C "$repo" merge -q --ff-only feature
check 'merging a branch without a CI run asks' '0|ask' "$(gate 'git push origin main')"
echo failure >"$CI_DIR/$sha"
check 'merging a branch whose CI failed asks' '0|ask' "$(gate 'git push')"
echo success >"$CI_DIR/$sha"
check 'merging a branch whose CI passed is left to auto mode' '0|' "$(gate 'git push origin main')"
check 'force-pushing the default branch asks' '0|ask' "$(gate 'git push --force origin main')"
git -C "$repo" branch -qd feature
echo fix >>"$repo/ok" && git -C "$repo" commit -qam 'small fix'
check 'a small fix committed on main is left to auto mode' '0|' "$(gate "git -C $repo push" /)"

notify() { jq -n --arg e "$1" --arg t "${2:-}" '{hook_event_name: $e, session_id: "s1", cwd: "/x/project", notification_type: $t, message: "Claude needs your permission"}' | "$hooks/executable_notify.sh"; }
notify Notification permission_prompt
check 'a permission prompt notifies with the project name' yes "$(has 'Claude Code · project' "$work/notified")"
: >"$work/notified"
notify UserPromptSubmit && notify Stop
check 'a short turn does not notify' 0 "$(wc -l <"$work/notified")"
echo $(($(date +%s) - 120)) >"$XDG_RUNTIME_DIR/claude-notify/s1.start"
notify Stop
check 'a long turn notifies quietly and replaces the last one' 'yes|yes' \
  "$(has urgency=low "$work/notified")|$(has replace-id=7 "$work/notified")"
((failures == 0))
