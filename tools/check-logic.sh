#!/bin/bash
# Build the RattleCallTable logic library (normally a Bazel repository rule) and check all logic libraries.
# usage: tools/check-logic.sh
# Paths are configured in tools/env.sh (RATTLE_SRC, RATTLE_BIN, X86_MODEL, ROOT).
set -uo pipefail
. "$(dirname "$0")/env.sh"
need "$RATTLE_BIN"; need "$SRC/bazel/hash_library.sh"; need "$X86_MODEL"
need "$SRC/logic/linux/table/model.lock"
export LC_ALL=C.UTF-8

rm -rf "$LG/calltable"
python3 "$ROOT/tools/gen_calltable.py" "$X86_MODEL" "$SRC/logic/linux/table/model.lock" "$LG/calltable/src" || exit 1

cd "$LG"
: > linux.hashes
while read n d; do
  case $d in /*) D=$d ;; logic/*) D=$ROOT/$d ;; *) D=$RATTLE_SRC/$d ;; esac
  (cd $D && files=$(find . -name '*.antt' | sed 's|^\./||' | LC_ALL=C sort) && bash $SRC/bazel/hash_library.sh $n $D $files) >> linux.hashes || echo fail $n
done < libs.txt
wc -l linux.hashes
logic_args
logicargs=("${logicargs[@]:4}")  # drop --logic-hashes H --checked-logic C: the logic step takes neither
rm -rf checked; mkdir -p checked
TIMEFORMAT="elapsed %R s"; time $RATTLE_BIN logic --crate-name logic --output checked --threads 8 --logic-hashes linux.hashes "${logicargs[@]}" > logic.log 2>&1; echo exit=$?
tail -30 logic.log
