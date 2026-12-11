---
name: tantivy-ci
description: Run tantivy's GitHub CI checks locally (nightly fmt, clippy, build, bench compile, nextest feature matrix, doctests) before pushing or opening a PR. Use when asked to "run CI", "check before PR", "will CI pass", or after finishing a change.
---

# Local CI for tantivy

Mirrors `.github/workflows/test.yml`. Run from the repo root. Stop at the first failing stage, fix, and re-run that stage.

Arguments: `quick` = stages 1–3 + tests for the touched crates only; default = everything.

## Stages

1. **Format** — `cargo +nightly fmt --all -- --check`. If it fails, run `cargo +nightly fmt --all` and show the diff.
   Only keep formatting changes in files touched by the current change; if unrelated files are reformatted, the
   local nightly differs from CI's — report it, don't commit those.
2. **Clippy** — `cargo clippy --tests 2>&1 | grep -E "^(warning|error)" -A5`. Fix warnings in touched code.
3. **Build** — `cargo build --all-features`
4. **Bench compile** — `cargo +nightly bench --no-run --profile=dev --all-features`
5. **Tests** — the three CI matrix rows:
   - all: `cargo nextest run --workspace --no-default-features --features mmap,stopwords,lz4-compression,zstd-compression,failpoints,stemmer,jitexpr,plain_codec`
   - quickwit: `cargo nextest run --workspace --no-default-features --features mmap,quickwit,failpoints,jitexpr,plain_codec`
   - none: `cargo nextest run --lib --no-default-features --workspace`
6. **Doctests** — `cargo test --doc --workspace --no-default-features --features mmap,stopwords,lz4-compression,zstd-compression,failpoints,stemmer,jitexpr,plain_codec`

For `quick`: find touched crates with `git diff --name-only $(git merge-base HEAD main)` plus `git status --short`, map paths
to crates (`src/` → `tantivy`, `<dir>/` → that workspace crate), and run `cargo nextest run -p <crate> --all-features`.

## Report

A short table: stage → pass/fail, plus failing test names / first error for each failure. Long-running stages
(tests) can go in the background.
