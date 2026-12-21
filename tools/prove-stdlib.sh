#!/bin/bash
# Prove the standard library crates by hand (no Bazel), following rattle/bazel/proofs.bzl.
# usage: tools/prove-stdlib.sh        (ONLY="core os" to restrict crates, REDO=1 to redo contracts)
# Paths are configured in tools/env.sh (RATTLE_SRC, RATTLE_BIN, RATTLE_NATIVE, ROOT).
set -uo pipefail
. "$(dirname "$0")/env.sh"
need "$RATTLE_BIN"; need "$SRC/library/core/src/lib.rt"; need "$RATTLE_NATIVE/core.rti"; need "$LG/checked"
OUT=$P; mkdir -p $OUT
L=core,os,access,heap,global,alloc,std
declare -A deps=([core]="" [os]="core" [global]="core" [access]="core os" [alloc]="core global" [heap]="core access os" [std]="core os access global alloc heap")
declare -A unproved=([core]="any-outline-unproved mem-unproved object-unproved slice-disjoint-unproved" [alloc]="alloc-unproved object-unproved vec-unproved" [std]="error-unproved object-unproved rc-object-counts-unproved string-unproved sync-arc-object-counts-unproved")
logic_args

spec_args() { # crate : specs/**.antt as name=path, plus proofs/Impls**.antt as ../proofs/...
  local c=$1 p
  (cd $SRC/library/$c && find specs -name '*.antt' | LC_ALL=C sort) | while read p; do printf '%s\n%s\n' "--antt" "${p#specs/}=$SRC/library/$c/$p"; done
  (cd $SRC/library/$c && { [ -f proofs/Impls.antt ] && echo proofs/Impls.antt; find proofs/Impls -name '*.antt' 2>/dev/null; } | LC_ALL=C sort) | while read p; do printf '%s\n%s\n' "--antt" "../$p=$SRC/library/$c/$p"; done
}
proof_args() {
  local c=$1 p
  (cd $SRC/library/$c && find proofs -name '*.antt' 2>/dev/null | LC_ALL=C sort) | while read p; do printf '%s\n%s\n' "--antt" "${p#proofs/}=$SRC/library/$c/$p"; done
}

for n in ${ONLY:-core os global access alloc heap std}; do
  o=(); for d in ${deps[$n]}; do o+=(--interface $RATTLE_NATIVE/$d.rti --codegen-interface $RATTLE_NATIVE/$d.rtc); done
  if [ $n != core ]; then case " ${deps[$n]} " in *" core "*) ;; *) o+=(--interface $RATTLE_NATIVE/core.rti --codegen-interface $RATTLE_NATIVE/core.rtc);; esac; fi
  libbelow=(); seen=" "
  for d in core ${deps[$n]}; do case "$seen" in *" $d "*) continue;; esac; seen="$seen$d "; [ $d = $n ] && continue; libbelow+=($d); done
  cb=(); rb=(); for d in ${libbelow[@]}; do cb+=(--contracts $OUT/$d.contracts); rb+=(--records $OUT/$d.contracts.records); done
  mapfile -t specs < <(spec_args $n)
  mapfile -t proofs < <(proof_args $n)
  up=(); for m in ${unproved[$n]:-}; do up+=(--unproved-module $m); done
  TIMEFORMAT="elapsed %R s"
  if [ ! -f $OUT/$n.contracts ] || [ -n "${REDO:-}" ]; then
  { time $RATTLE_BIN contracts --crate-name $n --output $OUT/$n.contracts --library-crates $L --threads 8 "${logicargs[@]}" "${o[@]}" "${cb[@]}" "${specs[@]}" --untracked $SRC/library/$n/src/lib.rt ; } > $OUT/$n.contracts.log 2>&1
  echo "$n contracts exit=$? $(grep elapsed $OUT/$n.contracts.log)"; tail -2 $OUT/$n.contracts.log
  fi
  [ -f $OUT/$n.contracts ] || continue
  if [ "${CONTRACTS_ONLY:-}" = 1 ]; then continue; fi
  { time $RATTLE_BIN theorem --crate-name $n --output $OUT/$n.theorem --library-crates $L --threads 8 --sliced "${logicargs[@]}" "${o[@]}" "${cb[@]}" --contracts $OUT/$n.contracts "${up[@]}" "${proofs[@]}" --untracked $SRC/library/$n/src/lib.rt ; } > $OUT/$n.theorem.log 2>&1
  echo "$n theorem exit=$? $(grep elapsed $OUT/$n.theorem.log)"; tail -3 $OUT/$n.theorem.log
  [ -f $OUT/$n.theorem ] || continue
  { time $RATTLE_BIN typing --crate-name $n --output $OUT/$n.typed --library-crates $L --threads 8 --sliced "${logicargs[@]}" "${rb[@]}" $OUT/$n.theorem ; } > $OUT/$n.typing.log 2>&1
  echo "$n typing exit=$? $(grep elapsed $OUT/$n.typing.log)"; tail -3 $OUT/$n.typing.log
done
ls -la $OUT | grep -v cache
