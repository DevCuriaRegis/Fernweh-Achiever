#!/usr/bin/env bash
# Check out exactly the recorded ONE inputs. All writes go to a new directory.
set -euo pipefail
umask 077
p=$(cd "$(dirname "$0")/.." && pwd)
[[ $# == 1 || $# == 3 ]] || { echo "Usage: bash server/prepare.sh NEW_WORKSPACE [LOCAL_SERVER LOCAL_DATABASE]" >&2; exit 2; }
root=$(realpath -m "$1")
mkdir -- "$root"
server=https://github.com/mangosone/server.git
database=https://github.com/mangosone/database.git
if [[ $# == 3 ]]; then
    server=$(realpath "$2")
    database=$(realpath "$3")
fi
checkout() {
    local src=$1 dest=$2 rev=$3 path
    local -a options=()
    git clone --no-hardlinks --no-checkout -- "$src" "$root/$dest"
    git -C "$root/$dest" checkout --detach "$rev"
    git -C "$root/$dest" submodule init
    if [[ $src == /* ]]; then
        options+=(-c protocol.file.allow=always)
        while read -r path; do
            [[ -e "$src/$path/.git" ]] || { echo "Initialize local submodule $path first"; exit 1; }
            options+=(-c "submodule.$path.url=file://$src/$path")
        done < <(git -C "$root/$dest" config -f .gitmodules --get-regexp '^submodule\..*\.path$' | cut -d' ' -f2-)
    fi
    git -C "$root/$dest" "${options[@]}" submodule update --init --recursive
    git -C "$root/$dest" submodule status --recursive >"$root/$dest.submodules"
    if grep -q '^[^ ]' "$root/$dest.submodules"; then echo 'Mismatched submodule'; exit 1; fi
    [[ -z $(git -C "$root/$dest" status --porcelain) ]]
}
checkout "$server" server 00afcf6f36f669e07659d767eb02a62415690a47
checkout "$database" database 157610b7bf32d8174fc857778cb6ba188854becf
bash "$p/server/patch.sh" "$root/server"
echo "Prepared $root"
