#!/bin/sh
# C64U 2600 Loader - the public zip: the loader and its games only (the
# standalone .prg files are for testing). Every folder has a file in it, as
# some FTP programs won't copy an empty folder.
# usage: tools/release.sh VERSION GAME.C26...      (run from the repo)
# by Chris Kewl
set -e
v=$1; shift
d=$(mktemp -d)
mkdir -p "$d/c64u-2600/games" "$d/c64u-2600/screenshots"
cp out/c64u-2600/c64u-2600.prg out/c64u-2600/MENU.OBJ out/c64u-2600/CONFIG.OBJ out/c64u-2600/LOOK.OBJ out/c64u-2600/ENGINE.OBJ out/c64u-2600/ENGINE2.OBJ tools/c64u-2600.cfg "$d/c64u-2600/"
cp tools/release-readme.txt "$d/c64u-2600/README.txt"
cp tools/screenshots-readme.txt "$d/c64u-2600/screenshots/README.txt"
cp "$@" "$d/c64u-2600/games/"
out="$PWD/out/c64u-2600-v$v.zip"
rm -f "$out"
(cd "$d" && zip -qr "$out" c64u-2600)
rm -rf "$d"
unzip -l "$out"
