---
name: hex-sync-upstream
description: Sync the personal Hex fork with kitlangton/Hex upstream while keeping local customizations. Use when the user asks to update Hex from upstream, sync the fork, pull upstream changes, or merge kitlangton/Hex.
---

# Hex Upstream Sync

This repo is a **personal fork** of [kitlangton/Hex](https://github.com/kitlangton/Hex). Local customizations live in git commits on `main`; upstream ships bug fixes and releases.

## Quick commands

```bash
# Check divergence
./dev/sync-upstream.sh --check

# Full sync (stash WIP, merge, rebuild personal app)
./dev/sync-upstream.sh --stash

# Merge only
./dev/sync-upstream.sh --no-install

# Sync and push fork
./dev/sync-upstream.sh --stash --push
```

## What the sync does

1. Ensures `upstream` remote points at `git@github.com:kitlangton/Hex.git`
2. Fetches and merges `upstream/main` into local `main`
3. Restores personal `README.md` (fork docs stay local)
4. Runs `./dev/install-personal.sh` → `~/Applications/Hex Personal.app`

## Personal customizations to preserve

When resolving merge conflicts, keep fork behavior in:

| Area | Keep personal |
|------|----------------|
| Hotkeys | `normalizeHotKeySettings()` in `HexSettings.swift` |
| Escape | Plain Esc free; `Ctrl+Esc` cancels (`HotKeyProcessor.swift`) |
| Strings | Personal localization keys (e.g. "Lock on single tap") |
| Project file | Usually take upstream: `git checkout --theirs Hex.xcodeproj/project.pbxproj` |
| README | Always personal fork README |

## After conflicts

```bash
git add <resolved-files>
git commit
./dev/install-personal.sh
```

## Install / rebuild only

```bash
./dev/install-personal.sh
```

Personal app details:
- Bundle ID: `com.vimcity.Hex.personal` (override with `HEX_PERSONAL_BUNDLE_ID`)
- Sparkle auto-update disabled in personal installs
- Build artifacts: `.build/DerivedData` (gitignored)

## Agent workflow

1. Run `./dev/sync-upstream.sh --check` first
2. If worktree is dirty, use `--stash` or ask user to commit
3. Run `./dev/sync-upstream.sh --stash` for full sync
4. If merge conflicts, resolve using the table above; prefer upstream for new features, personal for hotkey/Escape behavior
5. Run `cd HexCore && swift test` to verify core logic
6. Do not push to `origin` unless the user asks
