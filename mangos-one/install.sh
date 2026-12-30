#!/usr/bin/env bash
# Complete fresh Linux installation from a native data bake or an authorized Data directory.
set -euo pipefail
umask 077
[[ $# == 4 ]] || { echo "Usage: bash install.sh NEW_WORKSPACE OPERATOR 'Exact Realm Name' DATA"; exit 2; }
[[ $EUID != 0 ]] || { echo 'Use a dedicated non-root account'; exit 1; }
p=$(cd "$(dirname "$0")" && pwd)
work=$(realpath -m "$1")
data=$(realpath "$4")
bash "$p/prepare.sh" "$work" "$2" "$3"
if [[ ! -f "$data/data.manifest" ]]; then
    [[ -d "$data/${LOCALE:-enGB}" ]] || { echo 'Provide a complete client Data directory or a native bake'; exit 1; }
    mkdir "$work/data"
    "$work/stage/bin/tools/mangos-extractor" all --src "$data" --dest "$work/data" \
        --locale "${LOCALE:-enGB}" --threads "${JOBS:-2}" --no-menu
    data="$work/data"
fi
python3 "$p/server/manage.py" "$work" init "$data" --auth-port "${AUTH_PORT:-3724}" --world-port "${WORLD_PORT:-8085}"
python3 "$p/server/manage.py" "$work" account "${PLAYER_NAME:-PLAYERONE}"
python3 "$p/server/manage.py" "$work" start
echo "Unzip $work/Achiever.zip into the 8606 client's Interface/AddOns directory."
