# Tantivy — notes for Claude

Full-text search engine library in Rust (Lucene-like). Read `ARCHITECTURE.md` before touching
core/indexer/postings/query code — it explains segments, merges, DocId, fast fields, termdict.

## Repo layout
- Root crate `tantivy` (`src/`): `core`, `index`, `indexer`, `postings`, `positions`, `termdict`,
  `fastfield`, `store`, `query`, `collector`, `aggregation`, `tokenizer`, `schema`, `directory`.
- Workspace crates: `common`, `ownedbytes`, `bitpacker`, `stacker`, `sstable`, `columnar`,
  `tokenizer-api`, `query-grammar`, `jitexpr`.
- `tests/failpoints/` is a separate test binary (needs `--features failpoints`; `fail` is global, so these tests must
  not run multithreaded with others).
- `benches/`, `examples/` (most examples need the `mmap` feature).

## Commands
- Fast check: `cargo check --workspace --all-targets`
- Tests (one crate): `cargo nextest run -p <crate>`; one test: `cargo nextest run -p tantivy <filter>`
- Tests like CI ("all" matrix row):
  `cargo nextest run --workspace --no-default-features --features mmap,stopwords,lz4-compression,zstd-compression,failpoints,stemmer,jitexpr,plain_codec`
- No-feature build: `cargo nextest run --lib --no-default-features --workspace`
- Doctests: `cargo test --doc --workspace --features <same list>`
- Clippy (as CI): `cargo clippy --tests`
- Run the whole CI locally: the `tantivy-ci` skill (`.claude/skills/tantivy-ci`).
- Format: `cargo +nightly fmt --all` — **nightly is required** (rustfmt.toml uses unstable options). CI runs
  `cargo +nightly fmt --all -- --check`.
- Bench compile: `cargo +nightly bench --no-run --profile=dev --all-features`

## Conventions
- MSRV: Rust 1.91 — don't use newer std APIs. Editions are mixed: root crate, `ownedbytes`, `tokenizer-api` are
  2021, the other workspace crates are 2024.
- Imports grouped std / external / crate (`group_imports = "StdExternalCrate"`), module granularity; comments wrap at
  120 chars.
- `std::path::Path::exists` is disallowed by clippy — use `Path::try_exists`.
- Changes to on-disk formats (postings, store, columnar, sstable, fast fields) affect index compatibility — see
  `src/compat_tests.rs` and `tests/compat_tests_data/`. Flag any format change explicitly.
- Performance matters: this is a hot-path library. Avoid allocations in per-doc/per-term loops; prefer existing
  helpers in `common`, `bitpacker`, `ownedbytes`.
- Code under feature flags (`quickwit`, `jitexpr`, `failpoints`, `plain_codec`, compression) must still build with
  `--no-default-features`.

## Git workflow
- This is a standalone fork: `origin` = Svetleo/tantivy. Changes are never sent to quickwit-oss/tantivy and it is
  not synced from there (there is no `upstream` remote) — never push to, pull from or open PRs/issues on
  quickwit-oss/tantivy.
- **All changes go through PRs. Never commit or push directly to `main`.** For each change:
  1. `git checkout main && git pull origin main`, then `git checkout -b <short-kebab-name>`.
  2. Commit on the branch; run the `tantivy-ci` skill (at least `quick`) before opening the PR.
  3. `git push -u origin <branch>`, then `gh pr create --repo Svetleo/tantivy --base main`.
  4. Merge only when the user says so.
- `.claude/settings.json` has a hook that formats each edited `.rs` file with nightly rustfmt, using the owning crate's
  edition.
- A Stop hook (`.claude/hooks/stop-clippy.sh`) runs `cargo clippy --tests` on the crates with uncommitted `.rs`
  changes and blocks once on errors; it skips when nothing changed since its last check.
