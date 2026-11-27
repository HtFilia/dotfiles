---
paths:
  - "**/*.rs"
  - "**/Cargo.toml"
---

# Rust

- rustup's stable toolchain. `cargo fmt` and `cargo clippy --all-targets -- -D warnings`
  must pass before calling a change done.
- Release builds for anything GPU or simulation-heavy (`cargo run --release`).
- Tests, once the POC is validated: proptest for properties, criterion for
  hot paths, known values with explicit tolerances for numerics.
