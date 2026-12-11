#!/bin/bash
# Stop hook: if Rust files changed since the last check, run clippy on the touched crates only.
# Blocks Claude (exit 2) once on compile/clippy errors so it fixes them; never blocks twice in a row
# (stop_hook_active) and never re-checks an unchanged working tree.
input=$(cat)
[[ $(jq -r '.stop_hook_active // false' <<<"$input") == "true" ]] && exit 0

cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}" || exit 0

changed=$( { git diff --name-only HEAD -- '*.rs'; git ls-files --others --exclude-standard -- '*.rs'; } | sort -u)
[[ -z "$changed" ]] && exit 0

# Skip if this exact state of the .rs changes was already checked (pass or fail).
stamp="$(git rev-parse --git-dir)/claude-stop-clippy.hash"
hash=$( { git diff HEAD -- '*.rs'; git ls-files --others --exclude-standard -z -- '*.rs' | xargs -0 cat 2>/dev/null; } | shasum | cut -d' ' -f1)
[[ -f "$stamp" && "$(cat "$stamp")" == "$hash" ]] && exit 0
echo "$hash" > "$stamp"

# Map changed paths to packages: a workspace member dir -> its package name, anything else -> root `tantivy`.
pkgs=(); extra=()
while IFS= read -r f; do
  [[ -f "$f" ]] || continue  # deleted file
  top=${f%%/*}
  if [[ "$f" == */* && -f "$top/Cargo.toml" ]]; then
    p=$(grep -m1 -E '^name *= *"' "$top/Cargo.toml" | sed -E 's/.*"(.*)".*/\1/')
  else
    p=tantivy
    [[ "$top" == examples ]] && extra=(--examples)
  fi
  [[ " ${pkgs[*]} " == *" $p "* ]] || pkgs+=("$p")
done <<<"$changed"
[[ ${#pkgs[@]} -eq 0 ]] && exit 0

args=(); for p in "${pkgs[@]}"; do args+=(-p "$p"); done
out=$(cargo clippy "${args[@]}" --tests "${extra[@]}" --message-format=short 2>&1)
if [[ $? -ne 0 ]]; then
  {
    echo "cargo clippy ${args[*]} --tests ${extra[*]} failed on the changed Rust files. Fix these errors:"
    grep -E '(^|: )error' <<<"$out" | grep -v '^error: could not compile' | head -40
  } >&2
  exit 2
fi
exit 0
