#!/bin/bash
# Prove and give a verdict to a program crate in DIR (root DIR/src/main.rt), by hand without Bazel.
# usage: tools/prove-program.sh DIR NAME [--trial]
# Paths are configured in tools/env.sh (RATTLE_SRC, RATTLE_BIN, RATTLE_NATIVE, ROOT).
set -uo pipefail
. "$(dirname "$0")/env.sh"
need "$RATTLE_BIN"; need "$RATTLE_NATIVE/core.rti"; need "$P/std.theorem"; need "$LG/checked"
dir=$1 name=$2; shift 2
out=$dir/proved; mkdir -p $out
L=core,os,access,heap,global,alloc,std
logic_args
o=(); cb=(); th=(); for c in core os access global alloc heap std; do o+=(--interface $RATTLE_NATIVE/$c.rti --codegen-interface $RATTLE_NATIVE/$c.rtc); cb+=(--contracts $P/$c.contracts); th+=($P/$c.theorem); done
specs=(); [ -d $dir/specs ] && while read p; do specs+=(--spec "${p#specs/}=$dir/$p"); done < <(cd $dir && find specs -name '*.antt' | LC_ALL=C sort)
proofs=(); [ -d $dir/proofs ] && while read p; do proofs+=(--antt "${p#proofs/}=$dir/$p"); done < <(cd $dir && find proofs -name '*.antt' | LC_ALL=C sort)
TIMEFORMAT="elapsed %R s"
{ time $RATTLE_BIN theorem --crate-name $name --output $out/$name.theorem --library-crates $L --threads 8 "${logicargs[@]}" "${o[@]}" "${cb[@]}" "${specs[@]}" "${proofs[@]}" "$@" $dir/src/main.rt; } > $out/theorem.log 2>&1
rc=$?; echo "theorem exit=$rc $(grep elapsed $out/theorem.log)"
if [ $rc -ne 0 ]; then grep -v '^\s*$' $out/theorem.log | head -120; exit 1; fi
for a in "$@"; do [ "$a" = --trial ] && exit 0; done
{ time $RATTLE_BIN verdict --crate-name $name --output $out/$name --library-crates $L --threads 8 "${logicargs[@]}" "${th[@]}" $out/$name.theorem; } > $out/verdict.log 2>&1
rc=$?; echo "verdict exit=$rc $(grep elapsed $out/verdict.log)"; cat $out/verdict.log; ls -la $out
