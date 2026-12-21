# rattle-ledger

A feasibility spike: a minimal **double-entry bookkeeping ledger kernel** written in
[Rattle](https://github.com/anthropics/rattle) (a Rust-like, dependently typed language) with
specifications and proofs in AnTT.

**Status: proved.** `kernel/` passes `rattle theorem` and `rattle verdict` (both exit 0) with the
Rattle research preview, commit `3237c1496bb7566637d2bacf51c67d8c984d4e56` (Apache-2.0).
The verdict produces `kernel/proved/kernel`, a static-pie x86-64 Linux ELF, which runs and exits 0.
The published copy was re-proved from a clean checkout of these files on 2026-12-20 (theorem exit 0, verdict exit 0).

Rattle itself is a research preview: it is not maintained, does not accept contributions, and has not
been security audited. This repository is an experiment, not a production ledger.

## What is proved
Bounded in-memory ledger: 4 accounts, at most 4 legs per entry, journal capacity 8. A leg amount is
signed i64 (positive = debit, negative = credit). The crate is `#![total]`.

`Ledger` carries ghost invariants:
- `conserved`: sum of the 4 balances = 0
- `counted`: count ≤ 8
- `sized`: every recorded entry has len ≤ 4
- `journaled`: every recorded entry names valid accounts and its legs sum to 0

| Function | Proved |
|---|---|
| `total`, `legs_sum` | result equals the spec sum; i128 accumulation does not overflow |
| `Ledger::new` | zero balances, count 0, invariants hold |
| `find` | Some k ⇒ k < count and journal[k].id = id; None ⇒ no recorded entry has that id |
| `legs_valid` | result equals `all_accounts_ok` on the first `len` legs |
| `apply` | success ⇒ balances = `apply_legs` of the old balances; failure (checked_add overflow) ⇒ ledger unchanged; journal and count unchanged; invariant kept |
| `post` | every rejection (Duplicate, BadEntry, Unbalanced, Overflow, Full) leaves the ledger unchanged; invariant kept on success, so conservation holds after posting; duplicate id is rejected (idempotent re-post) |
| `reverse` | NotFound / AlreadyReversed / Overflow leave the ledger unchanged; on success the negated legs of the recorded entry are applied with checked arithmetic, the entry is marked reversed, invariants kept |

## Not done
- Proration / rounding bounds: `share` is defined in specs only, not implemented.
- No explicit ensures that a successful `post` appends exactly the entry, or that a successful
  `reverse` changes balances by exactly the negated legs (the ensures of `apply` state the latter
  for `apply` itself). The proved properties are the invariants plus "rejections do not mutate".
- `reversed` is not part of any invariant; double reversal is rejected by the flag check.
- No persistence, concurrency, multi-currency, or I/O.

## Layout
```
kernel/src/main.rt          the kernel (contracts inline)
kernel/specs/Lib.antt       AnTT specifications
kernel/proofs/Lib.antt      AnTT proofs
kernel/proofs/Invariants.antt
tools/env.sh                path configuration shared by the scripts
tools/build-libs.sh         build the unproved stdlib interfaces (.rti/.rtc) without Bazel
tools/check-logic.sh        build RattleCallTable and check the AnTT logic libraries
tools/gen_calltable.py      rebuild the RattleCallTable logic library from x86-model (as Bazel's rule does)
tools/prove-stdlib.sh       prove the standard library crates without Bazel
tools/prove-program.sh      theorem + verdict for a program crate
logic/libs.txt              the logic libraries and their locations
DESIGN.md                   model, proof obligations, trust boundary
```
The kernel sources, specs and proofs are byte-identical to the files that were proved in the spike.

## Reproduce (no Bazel; pipeline driven by hand)
Requirements: x86-64 Linux, bash, python3, and the Rattle research preview at commit `3237c1496`:
a source checkout (containing `antt/`, `rattle/` and `x86-model/`) plus the `rattle` executable.

```
git clone https://github.com/relationalproof/rattle-ledger && cd rattle-ledger
git clone https://github.com/anthropics/rattle ../rattle && git -C ../rattle checkout 3237c1496bb7566637d2bacf51c67d8c984d4e56

export RATTLE_SRC=$PWD/../rattle          # default: ../rattle
export RATTLE_BIN=/path/to/rattle         # default: $RATTLE_SRC/rattle/build/rattle
# optional: RATTLE_NATIVE (default ./native), X86_MODEL (default $RATTLE_SRC/x86-model), ROOT

bash tools/build-libs.sh                  # unproved library interfaces -> ./native
bash tools/check-logic.sh                 # checked logic -> logic/checked (about 10 s)
bash tools/prove-stdlib.sh                # proved stdlib -> stdlib-proofs/ (several minutes)
bash tools/prove-program.sh kernel kernel # theorem + verdict -> kernel/proved/
./kernel/proved/kernel; echo $?
```
All generated outputs (`native/`, `logic/checked/`, `logic/calltable/`, `stdlib-proofs/`,
`kernel/proved/`, logs, caches) are git-ignored.

Unproved build only (checks no proof, so no theorem covers it):
```
rattle build --unproved --crate-name kernel --output kernel.unproved ... kernel=kernel/src/main.rt,...
```

## Trust boundary
The kernel's MIR-level contracts and invariants are carried by Rattle's backend to x86-64 Linux bytes,
for a program that contains no foreign code; the proof ends at a tested model of x86/Linux.
The Rattle frontend (source to MIR) and the toolchain, stack/heap exhaustion, any FFI, persistence
(database, WAL, ACID), serialization of inputs, the CLI/HTTP shell, external payment rails and webhooks,
and the host OS and hardware stay outside the proof. See [DESIGN.md](DESIGN.md).

## License
Apache-2.0. See [LICENSE](LICENSE).
