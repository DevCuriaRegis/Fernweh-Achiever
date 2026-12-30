#!/usr/bin/env bash
# Retrieve the definition scripts only when the administrator runs the installer.
set -euo pipefail
umask 077
p=$(cd "$(dirname "$0")" && pwd)
dst=$(realpath -m "${1:?set definitions directory}")
pin=70efae53ed1766b6d29153cf3706c57b7d068fef
if [[ ! -e "$dst" ]]; then
    git -c core.autocrlf=false clone --no-checkout https://github.com/flekz-games/cmangos-achievements.git "$dst"
    git -C "$dst" -c core.autocrlf=false checkout --detach "$pin"
fi
[[ $(git -C "$dst" rev-parse HEAD) == "$pin" ]]
(cd "$dst/sql/install"; sha256sum -c "$p/inputs.sha256")
