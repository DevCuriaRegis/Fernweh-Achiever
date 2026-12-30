#!/usr/bin/env bash
# Build everything in a new tree without touching a running ONE installation.
set -euo pipefail
umask 077
p=$(cd "$(dirname "$0")" && pwd)
[[ $# == 3 ]] || { echo "Usage: bash prepare.sh NEW_WORKSPACE OPERATOR 'Exact Realm Name'"; exit 2; }
work=$(realpath -m "$1")
(cd "$p"; sha256sum --quiet -c SHA256SUMS)
if [[ ${RESUME:-0} == 1 ]]; then
    (cd "$work/server"; sha256sum --quiet -c "$p/server/patched.sha256")
else
    bash "$p/server/prepare.sh" "$work"
fi
bash "$p/sql/fetch.sh" "$work/definitions"
if [[ ! -d "$work/sql" ]]; then
    python3 "$p/sql/render.py" "$work/definitions/sql/install" "$work/sql"
fi
(cd "$work/sql"; sha256sum --quiet -c "$p/sql/rendered.sha256")
addon=$(mktemp -d "$work/.addon.XXXXXXXX")
trap 'rm -rf -- "$addon"' EXIT
python3 "$p/client/build.py" --operator "$2" --realm "$3" --output "$addon/Achiever.zip"
if [[ -e "$work/Achiever.zip" ]]; then
    cmp "$work/Achiever.zip" "$addon/Achiever.zip"
else
    mv "$addon/Achiever.zip" "$work/Achiever.zip"
fi
printf '%s\n' "$3" >"$work/realm.name"
if [[ -e "$work/binaries.sha256" ]]; then
    (cd "$work"; sha256sum -c binaries.sha256)
else
    bash "$p/server/build.sh" "$work"
fi
(cd "$work"; sha256sum Achiever.zip >Achiever.zip.sha256)
echo "Ready for fresh or existing installation in $work"
