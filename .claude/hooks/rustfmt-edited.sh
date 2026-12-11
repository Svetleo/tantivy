#!/bin/bash
# PostToolUse hook: format only the edited Rust file with nightly rustfmt (repo's rustfmt.toml needs nightly),
# using the edition of the crate that owns the file (the workspace mixes 2021 and 2024).
f=$(jq -r '.tool_input.file_path // empty')
[[ "$f" == *.rs && -f "$f" ]] || exit 0
d=$(dirname "$f"); edition=2021
while [[ "$d" != "/" ]]; do
  if [[ -f "$d/Cargo.toml" ]]; then
    e=$(grep -m1 -E '^edition *= *"' "$d/Cargo.toml" | sed -E 's/.*"([0-9]+)".*/\1/')
    [[ -n "$e" ]] && edition=$e
    break
  fi
  d=$(dirname "$d")
done
rustfmt +nightly --edition "$edition" --config skip_children=true "$f" >/dev/null 2>&1 || true
exit 0
