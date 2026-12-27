---
name: new-project
description: Scaffold a new project repository in ~/dev for the user (Python with uv, Rust with cargo, or TypeScript), with git, a justfile, README, CLAUDE.md and seeded fake data. Use when the user starts a new app, simulator, tool or POC, once its plan or name is agreed.
---

# New project

Create it only after the user has agreed on the name and the stack. Ask in
one numbered message for anything missing, with a recommended answer each.

## Steps

1. `~/dev/NAME` must not exist; look before creating. Then `git init`
   (starts on `main`), and do all the work on `feat/initial`.
2. Stack:
   - **Python:** `uv init --package NAME`, pin the Python version the
     libraries support (3.14 unless a GPU or ML library needs older), add
     `pyrefly` as a dev dependency with `[tool.pyrefly]` in `pyproject.toml`
     (`project-includes = ["src"]`). Polars for data. PyTorch from the CUDA
     index if the GPU is used.
   - **Rust:** `cargo init`, `[profile.release]` with `debug = 1` if
     profiling matters.
   - **TypeScript:** the framework's own creator, then `strict: true` and a
     `typecheck` script.
3. `justfile` with a commented recipe per task: `default` (`@just --list`),
   `run`, `dev` when there is a server, `check` (type checker or clippy),
   `test` once the POC is validated, `install` for a tool the user launches
   daily (`uv tool install --editable .`, a KDE desktop entry for GUI apps).
4. Fake data: a `fake` or `data` module generating data that matches the
   app's schema from a seed parameter (`numpy.random.default_rng(seed)`,
   Faker).
5. Secrets: if the app needs a key, read it from
   `~/.config/NAME/<service>.env` (mode 600, created by the user) and never
   from the repository. Add `.env*` to `.gitignore`.
6. `README.md`: what it does in two sentences, quick start with `just`
   commands, requirements.
7. `CLAUDE.md` in the repository:

   ```markdown
   # NAME

   One sentence: what it is and for whom.

   - Status: POC (no tests until the user validates it).
   - Stack: …
   - Commands: `just run`, `just check`, …
   - Git: branch per change; merge after green CI, or after `just check`
     where there is no CI.

   ## Decisions

   - YYYY-MM-DD: decision, and the reason the user gave.
   ```

   Decisions agreed during planning go here, not in memory: memory is per
   starting folder and does not reach sessions started in the repository.
8. First commit on `feat/initial` (`feat: scaffold NAME`), then build.
