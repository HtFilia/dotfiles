# dotfiles

chezmoi dotfiles for three machines (Fedora workstation, Debian 13
workstation, Debian 13 server); the source root is `home/`
(`.chezmoiroot`), so files at the repository root, such as this one and
`.claude/`, are never deployed. `README.md` and `docs/` explain each part.

- Changes: follow the `dotfiles-change` skill (`.claude/skills/`).
- The repository is public: no secrets, host names or employer details, even
  in templates. The author's name and site in the README header are
  deliberate. `tests/repo.sh` runs gitleaks over the history.
- Every key binding the repository configures, in any tool, must be typable
  on a French AZERTY keyboard without the digit row and without
  `[ ] { } | \ ~` (see Decisions).
- Content in English; Conventional Commits (`feat:`, `fix:`, `docs:`,
  `test:`, `refactor:`, `chore:`).
- Default branch `main`. Once every CI job passes on a branch, merge it into
  `main`, push, watch CI again, then `chezmoi apply` after `chezmoi diff`
  (the author's standing rule); an apply that runs the package script needs
  sudo and stays the author's.

## Decisions

| Date | Decision | Reason |
|---|---|---|
| 2026-11-15 | Bindings are AZERTY-compatible in every tool, installed now or later; broken ones are fixed, and `tests/repo.sh` lints for them. "No digit row" means the digits only: `(`, `)`, `-`, `=` and `"` are unshifted and allowed. `(` and `)` replace the `[` / `]` prefixes in Neovim and LazyGit. Scope: what the repository binds, the defaults `docs/KEYBINDINGS.md` teaches, and core actions with no other key; not Vim's own grammar. | The digits need Shift and the brackets AltGr on the author's keyboard. |
| 2026-11-15 | No advice to put a passphrase on SSH keys. | The author does not want one yet. |
| 2026-11-15 | The default branch is `main` here and in webfolio (renamed from `master`). | Coherent with `init.defaultBranch` and `git cleanup`. |
| 2026-11-15 | atuin and direnv are removed; fzf's Ctrl-R searches the history. | Unused: no sync server, no `.envrc` in any project. |
| 2026-11-15 | Language servers are installed by uv, rustup, npm and the package manager, pinned; Mason and `scripts/setup-editor.sh` go. Python uses Pyrefly and Ruff. | One pinned install path instead of an unpinned registry. |
| 2026-11-15 | gitleaks runs in a pre-commit hook of this repository only (`.githooks`), enabled by `chezmoi apply`; never a global hook. | Catch a secret before it is pushed, without touching other repositories. |
| 2026-11-15 | Dependabot updates GitHub Actions only; `just outdated` reports stale pinned binaries. | Dependabot cannot recompute the pinned checksums. |
| 2026-11-15 | Machine-specific tools (nvtop…) and the Podman quadlets stay out of this repository. | Not common to the three machines; the quadlets carry home-network details. |
| 2026-11-15 | The palette source and generator live outside this repository, which never names where. Their output (`Dusk.colors`, `kitty/dusk.conf`, `dusk_palette.lua`) is committed here as plain files, and `tests/repo.sh` checks the hand-written colours against them. | This repository is public and stands alone; the palette also serves private projects. |
| 2026-11-15 | The server is managed by chezmoi like the other machines: a daily timer applies file changes, `just vps-update` runs the package scripts that need sudo. | The server was still on the former scripts. |
| 2026-11-15 | `dotfiles-tools.md.tmpl` is the single reference for tools and aliases; `docs/ALIASES.md` merges into it. | A tool change touched seven files. |
| 2026-11-16 | With every machine on chezmoi, the migration guide and the "dropped platforms" test go; `.chezmoiremove` keeps only entries a machine has not applied yet. | They served the move away from the former scripts, now finished. |
| 2026-11-18 | The shared Git settings live in `~/.config/git/config`; `~/.gitconfig` belongs to the machine (`create_`, never changed). For one key the order is dotfiles < `~/.gitconfig.local` < `~/.gitconfig`. A one-time script removes the dotfiles' copy from existing `~/.gitconfig` files. | Each apply reverted the identity and the employer's settings that `git config --global` had written on the work workstation. |
| 2026-11-18 | Every managed config has a machine-local override. Tools that read a second file do so themselves; for the others, chezmoi merges `<name>.local.<ext>` into the managed file at apply time, so a change to that file needs `chezmoi apply`. | Any setting must be overridable on the machine being installed. |
| 2026-11-18 | VS Code: the dotfiles' keys win over the UI on apply, other keys written by the UI stay; `settings.local.json` and `keybindings.local.json` override the dotfiles. | Overrides belong in the local file; the UI must not silently lose them. |
| 2026-11-18 | fastfetch: `config.local.jsonc` replaces the module list and the logo as a whole. | Both are machine-specific. |
| 2026-11-24 | The zsh git aliases (`gs`, `ga`, `gc`, `gco`…) are back, on every machine; `gs` shadows Ghostscript. | The author uses them daily; their removal on 2026-11-15 was a mistake. |
| 2026-11-27 | Claude Code's generic setup lives here (`home/dot_claude/`): settings merged three ways (`~/.claude/settings.machine.json` > dotfiles > what Claude Code wrote; machine lists added to the dotfiles' lists), the language rules and the `plan-milestones` and `new-project` skills. Anything naming a machine stays in the machine file or a linked `~/.claude/CLAUDE.md`. | Make the setup reproducible without publishing host names; Claude Code rewrites its settings file, so a plain managed file would lose its writes. |
| 2026-11-27 | The "Concise" output style is a managed setting, on every machine. | It sat in `~/.claude/settings.local.json`, which Claude Code reads as project settings for sessions started in `~` only. |
| 2026-11-27 | Rules, skills and plugins are deployed on the `perso` context only. | Work repositories follow the employer's conventions, and Context7 sends questions to an outside service. |
| 2026-11-27 | Claude Code plugins: rust-analyzer, TypeScript and Context7 from the official marketplace; Pyrefly's language server and Playwright's MCP server from the repository's own marketplace (`~/.local/share/claude-plugins`), Playwright pinned to an exact `@playwright/mcp` release at least two weeks old, in headless Chromium with a throwaway profile. | The official Python plugin runs Pyright while Pyrefly is the checker here; the official Playwright plugin runs `@latest`. |
| 2026-11-27 | The read-only allowlist names narrow command forms; exec- or write-capable flags (`rg --pre`, `git --output`, `--ext-diff`, `journalctl --vacuum`) ask. | Allow rules skip auto mode's review, so they must never cover a command that runs or writes something. |
| 2026-11-27 | Merging into `main` after green CI, and the apply after it, no longer wait for the author to ask. | The author's standing rule for their own repositories. |
| 2026-11-27 | Claude Code hooks: `git-gate.py` (commit blocked on a gitleaks finding or a failing `just check`; push asks outside `~/.claude/push-allowed`, to forks, on a force-push of the default branch, or when a merged branch's CI has not passed) on every machine, the Docker hint on Fedora, desktop notifications on workstations. The push gate only ever asks, never approves. | Rules that must hold belong in hooks, not instructions; an approval from a hook would skip auto mode's review of the whole command line. |
| 2026-11-30 | Where `notify.sh` runs (workstations), Claude Code's own terminal notification is off (`preferredNotifChannel: notifications_disabled`). | In Kitty it sent a second notification (OSC 99) beside the hook's at the end of every turn. |
| 2026-12-07 | The desktop has a light theme too: Alpenglow is generated beside Dusk for Plasma, Kitty, Neovim and delta, and every other terminal tool names the sixteen terminal colours instead of hex values. The repository only makes each tool follow the desktop's colour scheme; what switches the scheme by the clock is machine-specific and lives outside. This reverses "the desktop stays dark". | The author wants a day theme that changes with the time of day. |
| 2026-12-04 | Claude Code's status line has two lines in the Starship prompt's separators and Dusk colours: model · effort meter and level │ session name │ Git branch and state │ lines changed │ duration, then context │ 5-hour and weekly limits │ cost and $/h │ cache hits. Context and limits warm from teal to red; a limit on course to run out before its reset is flagged. Picked as "Ledger" from a second lookbook of five; it replaces the one-line version of 2026-11-27 and keeps its meter. No icons, no pills, no state file. | The author changes the model and effort often, resumes sessions by name, and wants the session's analytics (context, limits, burn rate) in view without a command. |
