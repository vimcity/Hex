#!/bin/zsh

set -euo pipefail

ensure_upstream_remote() {
  local upstream_url=${HEX_UPSTREAM_URL:-git@github.com:kitlangton/Hex.git}

  if git remote get-url upstream >/dev/null 2>&1; then
    return 0
  fi

  printf 'Adding upstream remote: %s\n' "$upstream_url"
  git remote add upstream "$upstream_url"
}

ensure_origin_remote() {
  if git remote get-url origin >/dev/null 2>&1; then
    return 0
  fi

  printf 'origin remote is missing. Add your fork before syncing.\n' >&2
  exit 1
}
