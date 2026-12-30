#!/usr/bin/env bash
set -euo pipefail
umask 077
p=$(cd "$(dirname "$0")/.." && pwd)
work=$(realpath "${1:?specify prepared workspace}")
jobs=${JOBS:-2}
[[ $jobs =~ ^[1-9][0-9]*$ && ! -e "$work/stage" ]] || { echo "Use a new stage and a positive JOBS value"; exit 1; }
cd "$work"
(cd server && sha256sum --quiet -c "$p/server/patched.sha256")
cmake -S server -B build -DCMAKE_INSTALL_PREFIX="$work/stage" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O1 -DNDEBUG" \
    -DSCRIPT_LIB_ELUNA=OFF -DSCRIPT_LIB_SD3=ON -DPCH=ON -DPLAYERBOTS=OFF -DSOAP=OFF \
    -DBUILD_MANGOSD=ON -DBUILD_REALMD=ON -DBUILD_TOOLS=ON
cmake --build build --parallel "$jobs"
cmake --install build
g++ -std=c++17 -pthread -I server/src/shared "$p/tests/pressure.cpp" -o pressure
./pressure
sha256sum stage/bin/{mangosd,realmd} >binaries.sha256
echo "Installed to $work/stage. Queue test passed."
