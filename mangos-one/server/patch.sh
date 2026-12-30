#!/usr/bin/env bash
# For an already prepared disposable, clean detached checkout.
set -euo pipefail
p=$(cd "$(dirname "$0")/.." && pwd)
cd "${1:?specify clean ONE checkout}"
[[ $(git rev-parse HEAD) == 00afcf6f36f669e07659d767eb02a62415690a47 ]]
[[ $(git rev-parse --show-toplevel) == "$PWD" && -z $(git status --porcelain) ]] || { echo 'Use a clean checkout root'; exit 1; }
submodules=$(git submodule status --recursive)
if grep -q '^[^ ]' <<<"$submodules"; then echo 'Initialize pinned submodules first'; exit 1; fi
git apply --check "$p/one.patch"
git apply "$p/one.patch"
sha256sum --quiet -c "$p/server/patched.sha256"
echo 'Verified all patched files'
