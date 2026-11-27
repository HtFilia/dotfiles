#!/usr/bin/env -S python3 -I
"""Claude Code PreToolUse hook for Bash calls that run git.

Commit gate: before `git commit`, gitleaks scans the uncommitted changes
(staged, unstaged and untracked, since `git add` often runs in the same call)
and the repository's `just check` runs if its justfile has that recipe. A
failure blocks the call (exit 2) and Claude sees why.

Push gate: asks the user (permissionDecision "ask") before a push that goes
outside the repositories listed in ~/.claude/push-allowed (OWNER/REPO globs,
`#` comments), to a fork, to every branch at once, force-pushes the default
branch, or brings into the default branch a branch whose CI has not passed.
It never approves: an approval would cover the whole command line and skip
auto mode's review of the rest. Any error asks too.
"""

import fnmatch
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PUSH_ALLOWED = Path.home() / ".claude" / "push-allowed"
CHECK_TIMEOUT = 280  # seconds; the hook's own timeout in settings.json is 300
SEPARATORS = {"&&", "||", ";", "|", "|&", "&", "(", ")"}
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")
GITHUB_REPO = re.compile(r"github\.com[:/]+([^/]+)/([^/]+?)(?:\.git)?/?$")
CI_PASSED = {"success", "skipped", "neutral"}


def run(args: list[str], cwd: str, timeout: int = 60) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=timeout)


def git(cwd: str, *args: str) -> str:
    result = run(["git", *args], cwd)
    if result.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)}: {result.stderr.strip()}")
    return result.stdout.strip()


def strip_heredocs(command: str) -> str:
    """Drop heredoc bodies: a commit message may mention `git push`."""
    kept, pending = [], []
    for line in command.split("\n"):
        if pending:
            if line.strip() == pending[0]:
                pending.pop(0)
            continue
        kept.append(line)
        pending.extend(match.group(2) for match in HEREDOC.finditer(line))
    return "\n".join(kept)


def segments(command: str) -> list[list[str]]:
    """Split a command line into simple commands at shell operators."""
    lexer = shlex.shlex(strip_heredocs(command).replace("\n", " ; "), posix=True, punctuation_chars=True)
    lexer.whitespace_split = True
    parts: list[list[str]] = [[]]
    for token in lexer:
        if token in SEPARATORS:
            parts.append([])
        else:
            parts[-1].append(token)
    return [part for part in parts if part]


def resolve(path: str, cwd: str) -> str:
    return os.path.normpath(os.path.join(cwd, os.path.expandvars(os.path.expanduser(path))))


def git_calls(command: str, cwd: str) -> list[tuple[str, str, list[str]]]:
    """(subcommand, directory, arguments) of each `git commit` and `git push`."""
    calls = []
    for words in segments(command):
        while words and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", words[0]):
            words = words[1:]
        if not words:
            continue
        if words[0] == "cd":
            cwd = resolve(words[1] if len(words) > 1 else "~", cwd)
            continue
        if words[0] != "git":
            continue
        where, index = cwd, 1
        while index < len(words) and words[index].startswith("-"):
            option = words[index]
            if option == "-C" and index + 1 < len(words):
                where = resolve(words[index + 1], where)
                index += 2
            elif option in ("-c", "--git-dir", "--work-tree", "--namespace") and index + 1 < len(words):
                index += 2
            else:
                index += 1
        if index < len(words) and words[index] in ("commit", "push"):
            calls.append((words[index], where, words[index + 1 :]))
    return calls


def has_recipe(justfile: Path, recipe: str) -> bool:
    result = run(["just", "--justfile", str(justfile), "--summary"], str(justfile.parent))
    return result.returncode == 0 and recipe in result.stdout.split()


def gitleaks(args: list[str], cwd: str) -> str:
    """Findings of one gitleaks run, or "" when it found none."""
    result = run(["gitleaks", *args, "--redact", "--no-banner", "--no-color", "--log-level", "error", "-v"], cwd, timeout=120)
    if result.returncode == 0:
        return ""
    if result.returncode == 1:
        return (result.stdout + result.stderr).strip()
    raise RuntimeError(f"gitleaks failed: {result.stderr.strip()}")


def scan_secrets(root: str) -> str:
    reports = [
        gitleaks(["git", "--pre-commit", "--staged", root], root),
        gitleaks(["git", "--pre-commit", root], root),
    ]
    untracked = [name for name in git(root, "ls-files", "--others", "--exclude-standard", "-z").split("\0") if name]
    if untracked:
        with tempfile.TemporaryDirectory() as copy:
            for name in untracked:
                source = Path(root, name)
                if source.is_file() and source.stat().st_size < 5_000_000:
                    target = Path(copy, name)
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(source, target)
            config = Path(root, ".gitleaks.toml")
            extra = ["--config", str(config)] if config.exists() else []
            reports.append(gitleaks(["dir", *extra, copy], root).replace(copy + "/", ""))
    return "\n".join(report for report in reports if report)


def commit_gate(cwd: str) -> None:
    try:
        root = git(cwd, "rev-parse", "--show-toplevel")
    except (RuntimeError, OSError):
        return  # not a repository: git itself will refuse the commit
    problems = []
    if shutil.which("gitleaks"):
        leaks = scan_secrets(root)
        if leaks:
            problems.append("gitleaks found a secret in the uncommitted changes:\n" + leaks)
    justfile = next((Path(root, name) for name in ("justfile", "Justfile", ".justfile") if Path(root, name).exists()), None)
    if justfile and shutil.which("just") and has_recipe(justfile, "check"):
        try:
            result = run(["just", "--justfile", str(justfile), "check"], root, timeout=CHECK_TIMEOUT)
            if result.returncode != 0:
                tail = (result.stdout + result.stderr).strip().splitlines()[-60:]
                problems.append("`just check` failed:\n" + "\n".join(tail))
        except subprocess.TimeoutExpired:
            problems.append(f"`just check` did not finish within {CHECK_TIMEOUT} s.")
    if problems:
        print("Commit blocked by the commit gate (~/.claude/hooks/git-gate.py).\n\n" + "\n\n".join(problems), file=sys.stderr)
        sys.exit(2)


def allowed_repositories() -> list[str]:
    if not PUSH_ALLOWED.exists():
        return []
    lines = (line.split("#", 1)[0].strip() for line in PUSH_ALLOWED.read_text().splitlines())
    return [line for line in lines if line]


def gh_json(args: list[str], cwd: str):
    result = run(["gh", *args], cwd)
    if result.returncode != 0:
        raise RuntimeError(f"gh {' '.join(args[:2])}: {result.stderr.strip()}")
    return json.loads(result.stdout)


def ci_problem(repository: str, sha: str, root: str) -> str:
    """Why the CI of `sha` has not passed, or "" when it has (or there is no CI)."""
    if not git(root, "ls-tree", "--name-only", sha, ".github/workflows/"):
        return ""
    runs = gh_json(["run", "list", "--repo", repository, "--commit", sha, "--json", "name,status,conclusion"], root)
    short = sha[:9]
    if not runs:
        return f"no CI run found for {short}: push the branch and watch its CI first"
    if any(run["status"] != "completed" for run in runs):
        return f"CI is still running for {short}"
    failed = sorted({run["name"] for run in runs if run["conclusion"] not in CI_PASSED})
    return f"CI failed for {short} ({', '.join(failed)})" if failed else ""


def push_gate(cwd: str, args: list[str]) -> list[str]:
    root = git(cwd, "rev-parse", "--show-toplevel")
    options = [arg for arg in args if arg.startswith("-")]
    positional = [arg for arg in args if not arg.startswith("-")]
    if any(option in ("--all", "--mirror") for option in options):
        return ["it pushes every branch at once"]
    if positional:
        remote = positional[0]
    else:
        upstream = run(["git", "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"], root)
        remote = upstream.stdout.strip().split("/", 1)[0] if upstream.returncode == 0 else "origin"
    url = run(["git", "remote", "get-url", remote], root)
    url = url.stdout.strip() if url.returncode == 0 else remote
    match = GITHUB_REPO.search(url)
    if not match:
        return [f"{url} is not a GitHub repository listed in {PUSH_ALLOWED}"]
    repository = f"{match.group(1)}/{match.group(2)}"
    if not any(fnmatch.fnmatch(repository.lower(), pattern.lower()) for pattern in allowed_repositories()):
        return [f"{repository} is not listed in {PUSH_ALLOWED}"]
    info = gh_json(["repo", "view", repository, "--json", "isFork,defaultBranchRef"], root)
    if info.get("isFork"):
        return [f"{repository} is a fork"]
    default = (info.get("defaultBranchRef") or {}).get("name") or "main"
    deleting = any(option in ("-d", "--delete") for option in options)
    forcing = any(option in ("-f", "--force") or option.startswith("--force-with-lease") for option in options)
    current = git(root, "rev-parse", "--abbrev-ref", "HEAD")
    refspecs = positional[1:] or [current]
    reasons = []
    for refspec in refspecs:
        plus = refspec.startswith("+")
        source, _, target = refspec.lstrip("+").partition(":")
        target = (target or source).removeprefix("refs/heads/")
        if target == "HEAD":
            target = current
        if deleting or not source or target != default:
            continue
        if plus or forcing:
            reasons.append(f"it force-pushes {default}")
            continue
        sha = git(root, "rev-parse", f"{source}^{{commit}}")
        parents = git(root, "rev-list", "--parents", "-n", "1", sha).split()
        if len(parents) > 2:
            merged = parents[2]
        else:
            others = [name for name in git(root, "for-each-ref", "--points-at", sha, "--format=%(refname:short)", "refs/heads").split() if name != default]
            merged = sha if others else ""
        problem = ci_problem(repository, merged, root) if merged else ""
        if problem:
            reasons.append(problem)
    return reasons


def main() -> None:
    data = json.load(sys.stdin)
    command = (data.get("tool_input") or {}).get("command", "")
    cwd = data.get("cwd") or os.getcwd()
    try:
        calls = git_calls(command, cwd)
    except ValueError:  # unbalanced quotes: git will most likely refuse it too
        calls = [(name, cwd, []) for name in ("commit", "push") if re.search(rf"\bgit\b.*\b{name}\b", command)]
    reasons = []
    for subcommand, where, args in calls:
        if subcommand == "commit":
            commit_gate(where)
            continue
        try:
            reasons += push_gate(where, args)
        except Exception as error:  # noqa: BLE001 - any failure must ask, never let the push through unchecked
            reasons.append(f"the push gate could not check this push: {error}")
    if reasons:
        decision = {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": "Push gate: " + "; ".join(reasons) + ".",
        }
        print(json.dumps({"hookSpecificOutput": decision}))


if __name__ == "__main__":
    main()
