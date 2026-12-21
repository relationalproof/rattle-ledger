#!/bin/bash
# Shared configuration for the proof scripts. Source this file.
# Every path can be overridden with an environment variable:
#   RATTLE_SRC     Rattle source checkout root (the directory holding antt/, rattle/, x86-model/).
#                  Default: ../rattle beside this repository.
#   RATTLE_BIN     the rattle executable. Default: $RATTLE_SRC/rattle/build/rattle
#   RATTLE_NATIVE  directory with the unproved library interfaces <crate>.rti / <crate>.rtc.
#                  Default: $ROOT/native (built by tools/build-libs.sh)
#   X86_MODEL      the x86 model used to build the RattleCallTable logic library.
#                  Default: $RATTLE_SRC/x86-model
#   ROOT           this repository. Default: the parent of tools/.
ROOT=${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
RATTLE_SRC=${RATTLE_SRC:-$(cd "$ROOT/.." 2>/dev/null && pwd)/rattle}
RATTLE_BIN=${RATTLE_BIN:-$RATTLE_SRC/rattle/build/rattle}
RATTLE_NATIVE=${RATTLE_NATIVE:-$ROOT/native}
X86_MODEL=${X86_MODEL:-$RATTLE_SRC/x86-model}
SRC=$RATTLE_SRC/rattle
LG=$ROOT/logic
P=$ROOT/stdlib-proofs

need() { [ -e "$1" ] || { echo "missing: $1 (see README.md, section Reproduce)" >&2; exit 1; }; }

# Fills logicargs with the logic library arguments. Relative paths in libs.txt are
# relative to the Rattle checkout root; paths starting with logic/ are inside this repo.
logic_args() {
  logicargs=(--logic-hashes "$LG/linux.hashes" --checked-logic "$LG/checked")
  local n d D
  while read n d; do
    case $d in
      /*) D=$d ;;
      logic/*) D=$ROOT/$d ;;
      *) D=$RATTLE_SRC/$d ;;
    esac
    logicargs+=(--logic "$n=$D")
  done < "$LG/libs.txt"
}
