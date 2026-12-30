#!/usr/bin/env bash
# Supply a private option file that selects the intended instance.
set -euo pipefail
umask 077
base=$(cd "$(dirname "$0")" && pwd)
[[ $# == 4 ]] || { echo "Usage: bash apply.sh /absolute/client.cnf world_db character_db /path/to/sql/install"; exit 2; }
[[ $1 == /* && -f $1 && $2 =~ ^[a-zA-Z0-9_]+$ && $3 =~ ^[a-zA-Z0-9_]+$ && $2 != "$3" ]]
db=(mariadb --defaults-file="$1" --max-allowed-packet=256M --batch --skip-column-names)
verify() {
    local actual
    actual=$("${db[@]}" "$1" -e "$2")
    [[ $actual == "$3" ]] || { echo "Unexpected value in $1 ($actual, expected $3). Stopping."; exit 1; }
}
version='SELECT CONCAT_WS(".",version,structure,content) FROM db_version ORDER BY version DESC,structure DESC,content DESC LIMIT 1'
verify "$2" "$version" 22.9.4
verify "$3" "$version" 22.8.1
verify "$2" "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name LIKE 'achievement%'" 0
verify "$3" "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name LIKE 'character_achievement%'" 0
verify "$3" "SELECT engine FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='characters'" InnoDB
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 "$base/render.py" "$4" "$work/out"
"${db[@]}" "$2" <"$work/out/world.sql"
verify "$2" "SELECT CONCAT_WS(',',(SELECT COUNT(*) FROM achievement_dbc),(SELECT COUNT(*) FROM achievement_criteria_dbc),(SELECT COUNT(*) FROM achievement_category_dbc),(SELECT COUNT(*) FROM achievement_criteria_data),(SELECT COUNT(*) FROM achievement_reward),(SELECT COUNT(*) FROM achievement_reward_locale))" 1988,7975,89,2918,103,229
"${db[@]}" "$3" <"$work/out/characters.sql"
verify "$3" "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name IN ('character_achievement','character_achievement_progress') AND engine='InnoDB'" 2
