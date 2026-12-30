#!/usr/bin/env bash
# Fresh local instance only. Bind every statement to the private socket.
set -euo pipefail
export LC_ALL=C
work=$(realpath "${1:?prepared workspace}")
cd "$work"
db=(mariadb --no-defaults --protocol=SOCKET --socket="$work/local/db.sock" -Ns --max-allowed-packet=256M)
[[ $("${db[@]}" -e 'select @@datadir') == "$work/local/db/" ]]
[[ $(git -C database rev-parse HEAD) == 157610b7bf32d8174fc857778cb6ba188854becf ]]
[[ $(git -C database/Realm rev-parse HEAD) == f2bdf4029ad1c50c86ab5c35258105c8c036c5e5 ]]
[[ -z $(git -C database status --porcelain --untracked-files=all) ]]
for kind in Realm Character World; do
    case $kind in
        Realm) name=realm_db; expected=22.5.1;;
        Character) name=char_db; expected=22.8.1;;
        World) name=world_db; expected=22.9.4;;
    esac
    "${db[@]}" -e "CREATE DATABASE $name CHARACTER SET utf8 COLLATE utf8_general_ci"
    for f in database/$kind/Setup/*LoadDB.sql database/$kind/Setup/FullDB/*.sql database/$kind/Updates/Rel22/*.sql; do
        [[ -f $f && $f != */Rel22_01_001_Release_22.sql ]] || continue
        "${db[@]}" "$name" < "$f"
    done
    ver=$("${db[@]}" "$name" -e 'SELECT CONCAT_WS(".",version,structure,content) FROM db_version ORDER BY version DESC,structure DESC,content DESC LIMIT 1')
    [[ "$ver" == "$expected" ]] || { echo "$name version $ver unexpected"; exit 1; }
    echo "$name $ver"
done
[[ $("${db[@]}" realm_db -e "SELECT GROUP_CONCAT(username ORDER BY id) FROM account") == 'ADMINISTRATOR,GAMEMASTER,MODERATOR,PLAYER' ]]
"${db[@]}" realm_db -e 'DELETE FROM account WHERE id IN (1,2,3,4); DELETE FROM realmcharacters; DELETE FROM realmlist'
