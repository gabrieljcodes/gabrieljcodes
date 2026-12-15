#!/usr/bin/env bash
set -euo pipefail

# Sync the <!-- RELEASES:START --> ... <!-- RELEASES:END --> block in README.md
# Uses official GitHub API via `gh api` (GitHub Actions default), falling back to `curl` locally.

OWNER="${OWNER:-gabrieljcodes}"
REPOS=("relais" "telaio" "DLSS-Studio" "clapper")
README="${1:-README.md}"

fetch_latest_release() {
  local repo="$1"
  local json=""

  if command -v gh >/dev/null 2>&1; then
    json="$(gh api "repos/${OWNER}/${repo}/releases/latest" 2>/dev/null || true)"
  else
    if [ -n "${GITHUB_TOKEN:-}" ]; then
      json="$(curl -fsSL -H "Authorization: Bearer ${GITHUB_TOKEN}" -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/${OWNER}/${repo}/releases/latest" 2>/dev/null || true)"
    else
      json="$(curl -fsSL -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/${OWNER}/${repo}/releases/latest" 2>/dev/null || true)"
    fi
  fi

  if [ -z "$json" ]; then
    printf "%-14s %-12s %s" "$repo" "active dev" "—"
    return
  fi

  local parsed
  parsed="$(printf '%s' "$json" | python3 -c '
import json, sys
d = json.load(sys.stdin)
tag = d.get("tag_name") or ""
pub = (d.get("published_at") or "")[:10]
if tag:
    print(f"{tag}\t{pub or \"—\"}")
' 2>/dev/null || printf '%s' "$json" | node -e '
const d = JSON.parse(require("fs").readFileSync(0, "utf8"));
if (d && d.tag_name) {
  console.log(d.tag_name + "\t" + ((d.published_at || "").slice(0, 10) || "—"));
}
' 2>/dev/null || true)"

  if [ -z "$parsed" ]; then
    printf "%-14s %-12s %s" "$repo" "active dev" "—"
    return
  fi

  local tag pub
  IFS=$'\t' read -r tag pub <<< "$parsed"
  printf "%-14s %-12s %s" "$repo" "$tag" "$pub"
}

rows=()
for repo in "${REPOS[@]}"; do
  rows+=("$(fetch_latest_release "$repo")")
done

block="$(printf '```text\n')"
for line in "${rows[@]}"; do
  block+="${line}"$'\n'
done
block+='```'

README_PATH="$README" BLOCK="$block" node -e '
const fs = require("fs");
const path = process.env.README_PATH;
const block = process.env.BLOCK;
const content = fs.readFileSync(path, "utf8");
const start = "<!-- RELEASES:START -->";
const end = "<!-- RELEASES:END -->";
const sIdx = content.indexOf(start);
const eIdx = content.indexOf(end);
if (sIdx === -1 || eIdx === -1 || eIdx < sIdx) {
  throw new Error("Missing RELEASES markers in " + path);
}
const updated = content.slice(0, sIdx + start.length) + "\n" + block + "\n" + content.slice(eIdx);
fs.writeFileSync(path, updated, "utf8");
' 2>/dev/null || README_PATH="$README" BLOCK="$block" python3 -c '
import os
path = os.environ["README_PATH"]
block = os.environ["BLOCK"]
with open(path, "r", encoding="utf-8") as f:
    content = f.read()
start = "<!-- RELEASES:START -->"
end = "<!-- RELEASES:END -->"
s = content.index(start)
e = content.index(end)
updated = content[:s + len(start)] + "\n" + block + "\n" + content[e:]
with open(path, "w", encoding="utf-8") as f:
    f.write(updated)
'
