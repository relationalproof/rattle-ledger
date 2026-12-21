#!/bin/bash
# Build the unproved standard library interfaces (<crate>.rti, <crate>.rtc) without Bazel.
# usage: tools/build-libs.sh      writes to $RATTLE_NATIVE (default: $ROOT/native)
# Paths are configured in tools/env.sh (RATTLE_SRC, RATTLE_BIN, RATTLE_NATIVE, ROOT).
set -euo pipefail
. "$(dirname "$0")/env.sh"
need "$RATTLE_BIN"; need "$SRC/library/core/src/lib.rt"
N=$RATTLE_NATIVE; mkdir -p $N
LIB=$SRC/library
L=core,os,access,heap,global,alloc,std
declare -A deps=([core]="" [os]="core" [global]="core" [access]="core os" [alloc]="core global" [heap]="core access os" [std]="core os access global alloc heap")
cd $LIB
for n in core os global access alloc heap std; do
  o=()
  for d in ${deps[$n]}; do o+=(--interface $N/$d.rti --codegen-interface $N/$d.rtc); done
  $RATTLE_BIN interface --library-crates $L --crate-name $n --output $N/$n.rti --codegen-output $N/$n.rtc "${o[@]}" $n/src/lib.rt
  echo "done $n"
done
