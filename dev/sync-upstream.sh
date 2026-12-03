#!/bin/zsh

set -euo pipefail

repo_root=${0:A:h:h}
source "$repo_root/dev/lib/remotes.sh"

usage() {
  cat <<'EOF'
Sync this personal Hex fork with kitlangton/Hex upstream.

Usage:
  ./dev/sync-upstream.sh              # merge upstream, rebuild personal app
  ./dev/sync-upstream.sh --check      # show upstream/local divergence only
  ./dev/sync-upstream.sh --stash      # auto-stash WIP, sync, then pop stash
  ./dev/sync-upstream.sh --no-install # merge only, skip rebuild
  ./dev/sync-upstream.sh --push       # push merged main to origin after sync

Requires a clean worktree unless --stash is passed.
EOF
}

check_only=false
auto_stash=false
skip_install=false
push_origin=false

while (( $# > 0 )); do
  case "$1" in
    --check)
      check_only=true
      ;;
    --stash)
      auto_stash=true
      ;;
    --no-install)
      skip_install=true
      ;;
    --push)
      push_origin=true
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

cd "$repo_root"
ensure_origin_remote
ensure_upstream_remote

if $check_only; then
  exec "$repo_root/dev/check-upstream.sh"
fi

stash_name=""
if [[ -n $(git status --short) ]]; then
  if $auto_stash; then
    stash_name="hex-sync-upstream-$(date +%Y%m%d-%H%M%S)"
    printf 'Stashing local changes as "%s"\n' "$stash_name"
    git stash push -u -m "$stash_name"
  else
    printf 'Worktree not clean. Commit, stash, or rerun with --stash.\n' >&2
    exit 1
  fi
fi

readme_backup=$(mktemp "${TMPDIR%/}/hex-readme.XXXXXX")
cleanup() {
  rm -f "$readme_backup"
}
trap cleanup EXIT

cp "README.md" "$readme_backup"

printf 'Fetching upstream...\n'
git fetch upstream

printf 'Merging upstream/main...\n'
if ! git merge upstream/main; then
  cat <<'EOF' >&2

Merge stopped with conflicts.

Personal files that often need manual resolution:
  - HexCore/Sources/HexCore/Settings/HexSettings.swift (keep normalizeHotKeySettings)
  - HexCore/Sources/HexCore/Logic/HotKeyProcessor.swift (Escape / Ctrl+Esc behavior)
  - Localizable.xcstrings (keep personal strings + upstream additions)
  - Hex.xcodeproj/project.pbxproj (usually take upstream: git checkout --theirs)

After fixing:
  git add <resolved-files>
  git commit
  ./dev/install-personal.sh
EOF
  exit 1
fi

cp "$readme_backup" "README.md"
if ! git diff --quiet -- README.md; then
  git add README.md
  git commit -m "Keep personal README after upstream sync"
fi

if ! $skip_install; then
  "$repo_root/dev/install-personal.sh"
fi

if $push_origin; then
  git push origin main
fi

if [[ -n $stash_name ]]; then
  if git stash list | grep -F "$stash_name" >/dev/null; then
    printf 'Restoring stashed changes...\n'
    git stash pop
  fi
fi

printf 'Upstream sync complete.\n'
