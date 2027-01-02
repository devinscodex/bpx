#!/bin/sh
# from WSL the Windows paint.exe (the app example) when an output folder is given:
#   ./build.sh [/mnt/c/...]
# Needs Blood; for Windows also Blood, LLVM and VS Build Tools there.
# BPX_BUILD names another Windows staging folder (it is emptied first).
set -e
cd "$(dirname "$0")"
B=${BLOOD:-$HOME/.local/blood-toolchain/blood}
"$B" test
[ -n "$1" ] || exit 0
win=/mnt/c/Users/$(cd /mnt/c && cmd.exe /c 'echo %USERNAME%' | tr -d '\r')
editbin=$(ls "/mnt/c/Program Files (x86)/Microsoft Visual Studio/2022/BuildTools/VC/Tools/MSVC"/*/bin/Hostx64/x64/editbin.exe | tail -1)
out=${BPX_BUILD:-$win/bpx-build}
rm -rf "$out"
mkdir -p "$out" "$1"
cp workspace.blood package.lock "$out/"
# Every package folder, with its Blood and C sources.
for p in */package.blood examples/*/package.blood; do
    d=${p%/*}
    mkdir -p "$out/$d"
    for f in "$d"/*.blood "$d"/*.c "$d"/*.h; do [ -e "$f" ] && cp "$f" "$out/$d/"; done
done
(cd "$out" && "$win/AppData/Local/Programs/Blood/bin/blood.exe" build paint.main --release -o paint.exe)
cp "$out/paint.exe" "$1/"
(cd "$1" && "$editbin" /nologo /SUBSYSTEM:WINDOWS paint.exe)
