#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

names="$(python3 -c '
import json, sys
manifest = json.load(sys.stdin)
print(manifest["plugins"][0]["name"], manifest["name"])
' < "$ROOT_DIR/.claude-plugin/marketplace.json")" || fail "cannot read marketplace.json"
read -r plugin marketplace <<< "$names"

line="$(grep '^/plugin install ' "$ROOT_DIR/README.md")" || fail "README is missing /plugin install"
target="${line#/plugin install }"
[[ "${target%%@*}" == "$plugin" ]] || fail "README plugin is ${target%%@*}, expected $plugin"
[[ "${target#*@}" == "$marketplace" ]] || fail "README marketplace is ${target#*@}, expected $marketplace"

echo "fresheyes-readme contract tests passed"
