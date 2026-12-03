#!/bin/zsh

set -euo pipefail

repo_root=${0:A:h:h}
exec "$repo_root/dev/sync-upstream.sh" "$@"
