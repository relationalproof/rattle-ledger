# Design, proof obligations, and TCB

## Model
- `Leg { account: usize, amount: i64 }`, signed amount.
- `Entry { id: u64, legs: [Leg; 4], len, reversed }`.
- `Ledger { balances: [i64; 4], journal: [Entry; 8], count }`.
- Specs (`kernel/specs/Lib.antt`) define `sum_z`, `entry_sum`, `apply_legs`, `neg_legs`, `all_accounts_ok`, `entry_ok`.

## Proof obligations and outcome
1. Balanced posting: `post` rejects when sum of legs ≠ 0. Proved as part of `post` (rejection leaves state unchanged; invariant kept).
2. Global conservation: invariant `sum balances = 0`, preserved by `new`, `apply`, `post`, `reverse`. Proved.
3. Overflow safety: balances updated only through `checked_add` on a copy; negation through `checked_neg`; sums accumulated in i128. No silent wrap. Proved. (`#[total]`: no panic, termination.)
4. Idempotent posting: duplicate id ⇒ `Duplicate`, state unchanged. Proved.
5. Reversal: applies negated legs; AlreadyReversed/NotFound/Overflow unchanged. Proved for invariants and non-mutation on rejection.
6. Proration: not implemented.

## Friction observed
- Bazel is the supported driver and is not installed; the logic check, stdlib proofs, theorem and verdict steps were reproduced by hand.
- Loop invariants and measures must be written by hand; default tactics left several goals that needed explicit lemmas (list `set`, `take`, negation).
- Spec definitions marked non-unfoldable need `unfolding` lines; `+` on ℕ does not compute on variables.
- No AnTT step-limit failure was hit.

## Proved vs TCB (from Rattle README/docs, commit 3237c1496)
Proved: the kernel's MIR-level contracts and invariants, carried by the backend to x86-64 Linux bytes
for this program, which contains no foreign code. The proof ends at a tested model of x86/Linux.

TCB / not covered:
- Rattle frontend (source to MIR) is trusted; the toolchain is a research preview, not maintained, not security audited.
- Stack/heap exhaustion can still abort a verified program.
- Any FFI: foreign contracts are axioms, and no theorem covers executables that contain foreign code.
- Persistence (database, WAL, ACID), serialization/ABI of inputs, CLI/HTTP shell, external payment rails/webhooks, host OS and hardware.
- That the caller feeds the kernel the intended entries (authorization, idempotency-key generation) is outside the kernel.
