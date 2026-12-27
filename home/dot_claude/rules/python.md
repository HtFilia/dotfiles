---
paths:
  - "**/*.py"
  - "**/pyproject.toml"
---

# Python

- uv for everything: `uv run`, `uv add`, `uv add --dev`, `uv venv`. Never
  `pip install` into the system Python (3.14); each project pins its own
  version (`requires-python`, `.python-version`).
- Annotate every function signature and public API; let local variables be
  inferred. Type-check with Pyrefly (`uv add --dev pyrefly`,
  `uv run pyrefly check`, configured under `[tool.pyrefly]`), not mypy or
  basedpyright. An editor may show other diagnostics (Pylance in VS Code);
  Pyrefly's result is the one that counts.
- Data: Polars for new projects, with lazy queries, strict dtypes and all 16
  threads. Convert with `.to_pandas()` only at the edge where a library
  requires pandas.
- No Jupyter notebooks: write modules and scripts run with `uv run`.
- Fake data: `numpy.random.default_rng(seed)` for series and prices, Faker
  for names and text, with the seed as a parameter.
- PyTorch: install from the PyTorch CUDA index through uv (no CUDA toolkit on
  this machine).
- Tests, once the POC is validated: pytest, Hypothesis for properties,
  pytest-benchmark for hot paths.
