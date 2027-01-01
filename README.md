# etna-lean-stlc

Simply Typed Lambda Calculus property-based testing workload for
[Etna](https://github.com/alpaylan/etna-cli) (Lean 4, [Plausible](https://github.com/leanprover-community/plausible)).

A native Lean 4 port (no extraction) of ETNA's STLC workload: github.com/jwshii/etna,
`workloads/Coq/STLC` (line-by-line port, via
[etna-rocq-stlc](https://github.com/alpaylan/etna-rocq-stlc)) and `workloads/Haskell/STLC`.
`Expr.Bool` is named `EBool` to avoid clashing with Lean's `Bool`. The shared runner, test loop
and property combinators come from [etna-lean-lib](https://github.com/alpaylan/etna-lean-lib).
Four more strategies, in the `basalt/` subpackage, run the same properties under Basalt generators,
and each of them also under each of Basalt's backends ([Basalt strategies](#basalt-strategies)).
Part of [ephyra](https://github.com/datadog-labs/ephyra) (bug quantification).

## Usage

```
etna experiment create my-exp
etna workload add https://github.com/alpaylan/etna-lean-stlc
```

By hand (Lean `v4.36.0` via elan):

```
lake build
lake exe etna list
lake exe etna STLC active <property|all> <strategy> [--seed N] [--size N] [--attempts N]
                [--shrink] [--shrink-steps N]
```

The runner prints one JSON line per (property, strategy) run: `variant`, `property`,
`strategy`, `seed`, `size`, `attempts`, `tests`, `discards`, `gen_errors`, `status` (etna-cli's
`FoundBug`, `GaveUp` or `Passed`), `foundbug`, `time_s`, `counterexample` (the inputs' `repr`s, or
`null`), and with `--shrink` also `shrunk`: the counterexample greedily shrunk (only candidates that
still fail are kept, so it is a failing input). Runs are deterministic per seed, and `--shrink` does
not change the run itself.

Shrinking: `Typ` uses Plausible's derived `Shrinkable`; `Expr` has a hand-written one in
`Strategies.lean`, the derived candidates plus type-directed ones (a redex `App (Abs t b) a` also
tries `App (Abs t' b) (zeroValue t')` for each smaller type `t'`), because derived shrinking gets
stuck on typed terms: its type-changing candidates are ill-typed and get discarded.

### Mutants

Mutants are [marauders](https://github.com/alpaylan/marauders) variations in
`EtnaLean/STLC/Impl.lean` (Lean syntax: `/-| name -/` starts a variation and is followed by the
correct code, `/-|| m -/` introduces variant `m` whose code sits in a `/-|` ... `-/` comment, and
`/- |-/` ends the variation). The workload has a single runner variant, **`active`**: whatever code
is currently active in `Impl.lean`. The correct code is active in the checked-in file.

```
marauders list                        # 5 variations, 10 mutants
marauders set subst_var_none          # activate a mutant in place
lake build && lake exe etna STLC active all bespoke
marauders reset                       # back to the correct code
```

etna-cli does the same: it runs marauders `reset_all` + `set_variant` for the task's mutation,
then the build steps (`lake build`), then the `solve` step (for `bespoke` and `typeBased`:
`lake exe etna STLC active ${property} ${strategy} --seed ${seed}`, run in `${workload_path}`; for
the Basalt strategies see [Basalt strategies](#basalt-strategies)).

## Contents

```
EtnaLean/STLC/Base.lean        Typ, Expr, Ctx (shared by the correct code and every mutant)
EtnaLean/STLC/Impl.lean        shift, subst, substTop, pstep, multistep, with the 10 mutants
EtnaLean/STLC/SpecLib.lean     the unmutated type checker (getTyp, typeCheck, mt, mtypeCheck, ...)
EtnaLean/STLC/Props.lean       the properties' record
EtnaLean/STLC/Spec.lean        SinglePreserve, MultiPreserve (over the active Impl)
EtnaLean/STLC/Strategies.lean  bespoke and typeBased generators, the property tests
EtnaLean/STLC/Registry.lean    the workload value for the runner (variant `active`)
Main.lean                      the runner (`Etna.runMain [STLC.workload]`)
etna.toml, steps.json, marauder.toml   Etna metadata
results/stlc-seed0.jsonl       the seed-0 campaign (below)
basalt/                        the Basalt strategies (a separate Lake package; "Basalt strategies")
  BasaltStlc/Gen.lean          the ported generators and their sized variants
  BasaltStlc/Props.lean        the properties as Basalt properties
  BasaltStlc/Main.lean         the runner `etna_basalt`
  BasaltStlc/Naive.lean        the weak generator `basaltNaive`
  BasaltStlc/Modes.lean        the `<generator><Mode>` strategies (run by `etna_basalt`)
  BasaltStlc/FuzzMain.lean     the fuzz executable `basalt_fuzz` (Basalt's `fuzz-run/build.sh`)
  BasaltStlc/PlainMain.lean    `basalt_plain`: uninstrumented random testing; `bytes`, `record`
  BasaltStlc/BytesBackend.lean `basalt_plain`'s `bytes` backend
  etna-measure.py, measures.py   the `sample` capability of the `<generator><Mode>` strategies
results/stlc-basalt-seed0.jsonl   the Basalt strategies' campaign
```

- **Properties**: `SinglePreserve` (one parallel reduction step preserves the type) and
  `MultiPreserve` (40 steps of `multistep pstep` preserve the type). Inputs that do not type-check
  are discarded.
- **Strategies**: `bespoke` (`BespokeGenerator.v`'s `gSized`: well-typed closed terms by weighted
  backtracking over variables, applications and introductions, `genExpr [] typ 5`) and
  `typeBased` (`TypeBasedGenerator.v`: derived `Arbitrary` for `Typ` and `Expr`).
  `basaltTyped`, `basaltTypedSized`, `basaltNaive` and `basaltScoped` are Basalt generators, in the `basalt/`
  subpackage, and `<generator><Mode>` runs one under one of Basalt's backends
  ([Basalt strategies](#basalt-strategies)).
- **Mutations** (10): `shift_var_none`, `shift_var_all`, `shift_var_leq`, `shift_abs_no_incr`,
  `subst_var_all`, `subst_var_none`, `subst_abs_no_shift`, `subst_abs_no_incr`,
  `substTop_no_shift`, `substTop_no_shift_back`.

## Campaign results

From the port's status report (2026-12-15):

Ported from `etna-rocq-stlc`: 10 mutants (`shift_*`, `subst_*`, `substTop_*`), 2 properties
(`SinglePreserve`, `MultiPreserve`), `bespoke` (well-typed backtracking) and `typeBased`.
`Expr.Bool` is named `EBool` to avoid clashing with Lean's `Bool`. `Sf` passes both properties.
- **Campaign** (`results/stlc-seed0.jsonl`, 44 runs, 10^5 attempts): **20/20** tasks found by
  `bespoke` (0.04–20.4 s); `typeBased` missed `shift_var_leq` and `subst_abs_no_shift`.

In `results/stlc-seed0.jsonl` the variant `Sf` is the correct code and the other variants are the
mutants (the campaign ran on per-mutant modules; this repo runs the same code as `active` after
`marauders set`). The etna.toml tasks are exactly the 20 found (mutation, property) pairs; each
witness is that campaign row's counterexample shrunk (the row rerun after `marauders set`, same
property, strategy, seed, size and attempts, plus `--shrink`), written as `(arg1 ...)`: the input
`repr`s with whitespace collapsed, each non-atomic one in parentheses (the Rocq workloads' form).
The 20 witnesses are 164-266 bytes (the unshrunk ones were 18-67 KB).

`etna.toml` starts with a baseline group (`mutations = []`, both properties, no witnesses), so
etna-cli runs the correct code too. Each mutation group has a `[tasks.injection]` block (`kind =
"marauders"`, the line of the variant's header in `EtnaLean/STLC/Impl.lean` and the function it
is in) and a `[tasks.bug]` block (the invariant the mutant breaks, and how).

## Basalt strategies

Four more strategies, `basaltTyped`, `basaltTypedSized`, `basaltNaive` and `basaltScoped`, run the
same 2 properties (the active `Impl.lean`'s `Spec.props`, called, not copied) under [Basalt](https://github.com/hgoldstein95/basalt)
(commit `08d314691a93f5c749e1bf578cc0b4d1736104d6`), a library of random generators for PBT. Each generator also runs under each of Basalt's backends, as
the strategy `<generator><Mode>` ([Basalt's backends](#basalts-backends)).
**Use `basaltTypedSized` for etna-cli experiments**: `basaltTyped` is unbounded and on the correct
code can exhaust memory before etna-cli's timeout (below), and so can the `basaltTyped<Mode>`
strategies, which have no test budget at all.

**Packaging.** Basalt requires Mathlib (`v4.36.0`) and SplitMix, so it lives in its own Lake package,
`basalt/` (`basalt/lakefile.lean`, its own `lake-manifest.json`): it requires this workload
(`require «etna-lean-stlc» from ".."`, which brings etna-lean-lib) and Basalt. The root package does
not depend on it and stays Mathlib-free. There is one Plausible in `basalt/`: etna-lean-lib's
(`v4.36.0`) and Mathlib `v4.36.0`'s (`main`) are the same commit, `054b228`, so nothing is overridden.

**Generators** (`basalt/BasaltStlc/Gen.lean`) are ported from Basalt's own STLC example
(`BasaltExamples/STLC/GenType.lean`: `genType`; `BasaltExamples/STLC/GenTerm.lean`:
`Bool.arbitrary`, `genBool`, `varsWithType`, `genZero`, `genTerm`; MIT license, Copyright (c) 2026
Harrison Goldstein & Ernest Ng, kept in the file's header), definitions only (not the theorems).
Basalt's `Ty.Bool` / `Ty.Fun` and `Term.Bool` / `Var` / `App` / `Abs` are this workload's
`TBool` / `TFun` and `EBool` / `Var` / `App` / `Abs`, one to one. Basalt's examples have one STLC
term generator (no second, e.g. filtering, one). Neither generator calls the implementation under
test, so the inputs do not depend on the active mutant.

- `basaltTyped`: `genTyped`: a type from `genType` (`TBool` or, weight 1 each, `TFun` of two
  recursive draws), then a closed term of that type from `genTerm [] τ` (uniformly: `genZero`, a
  variable of that type when the context has one, an application at an argument type drawn by
  `genType`, or the type's introduction form). This is Basalt's generator unchanged. It takes no size
  or fuel, so none was chosen (`bespoke`'s depth 5 and its Plausible-drawn type have no counterpart),
  and the runner reports `size` 10, the root runner's default.
- `basaltTypedSized`: `genTypedSized`, not in Basalt: `genTypeSized` and `genTermSized`, the same
  generators bounded by Basalt's own sizing combinator (`Basalt/Sized.lean`: `Sized.sized` /
  `Sized.resize`, run with `WithSize` at size 5, `bespoke`'s depth). At size `n + 1` each is the
  original with its recursive calls (and `genTermSized`'s application argument type) at size `n`; at
  size 0 only the non-recursive branches remain (`TBool`; `genZero` or a variable). So the type and the
  term both have depth at most 5 (in 20,000 seed-0 draws the largest term had 68 constructors, not
  counting types).
- `basaltNaive`: `genExprNaive 5` (`basalt/BasaltStlc/Naive.lean`): the Basalt counterpart of
  `typeBased`, every constructor equally likely, depth at most 5, variables drawn from `[0, 4]`
  whatever the context and types arbitrary, so most terms are ill-typed and are discarded: a weak
  generator.
- `basaltScoped`: `genExprScoped 5 0` (`basalt/BasaltStlc/Scoped.lean`): `basaltNaive`'s
  constructors and types, but closed and well scoped (every variable's index is below the number of
  binders around it, and `Var` is not drawn with none in scope), so only the types are left to
  chance. On 10^4 draws (seed 7) the properties discard 43% of its terms (`basaltNaive`: 64%;
  `basaltTypedSized`: none).

Why the bound: Basalt proves `genType` and `genTerm` critical (almost surely terminating, with no
finite bound on the expected cost; `GenType.lean`, `Termination.lean`, `Cost.lean` there). The sizes
are heavy-tailed, so the largest of `N` draws grows like `N ^ 2`: on the correct code (where nothing
stops a run early) `basaltTyped` passes 5,000 attempts in 8 s and 10,000 in 77 s, nearly all of it
generating one huge term, and at 20,000 attempts the run was killed at the 20 GB memory cap.

Each property draws its one `Expr` argument from the generator, then `assume`s on `none` and
`check`s on `some b` (`basalt/BasaltStlc/Props.lean`).

**Running.** When running standalone, fetch Mathlib's build cache in `basalt/` once before the first Basalt
build (under etna-cli the setup step does it, below); without it Lake builds Mathlib from source:

```
cd basalt
lake exe cache get
lake build
lake exe etna_basalt STLC active <property|all> <basaltTyped|basaltTypedSized|basaltNaive|basaltScoped> [--seed N] [--attempts N]
```

The JSON line is the root runner's. A run tests the Basalt property at its `IO` interpretation
(SplitMix), the generator reseeded with `SplitMix.ofSeed seed` before each property, so it is
deterministic in its seed and attempt budget. It makes at most `--attempts` attempts (discards
included, default 200000) or stops at the first failure, as the root runner does. `size` is the
strategy's (10 for `basaltTyped`, which takes none; 5 for `basaltTypedSized`, `basaltNaive` and
`basaltScoped`),
`gen_errors` is always 0 (a Basalt draw cannot fail), and there is no `--size` or `--shrink`.

`steps.json` keys its setup, build and solve steps on the strategy (a `Match` over the tags
`plausible`, `basalt` and `basaltModes`). For a Basalt strategy, setup fetches Mathlib's cache in
`basalt/` once per workload checkout (`"once": true`) and the build runs `lake build` at the root and
then `lake build etna_basalt basalt_plain` in `basalt/`, and for a `<generator><Mode>` strategy also
Basalt's `fuzz-run/build.sh` (below); for a Plausible strategy both are no-ops beyond the root `lake
build`, so a Plausible experiment never downloads or builds Mathlib. etna-cli builds before each task
whose strategy needs a different build than the last one, so Basalt is built outside the timed solve.
Solve runs `lake exe etna ...` at the root or the built `basalt/.lake/build/bin/etna_basalt ...`. This
needs etna-cli 0.2.1 or later (strategy-keyed builds, alpaylan/etna-cli#87; 0.2.0 rejects a `Match`
on the strategy in build steps).

**Results.** `results/stlc-basalt-seed0.jsonl` (Basalt `ffca97e`): every (variant, property, Basalt strategy), seed 0
(the `variant` field there is the activated mutant, `Sf` for the base code, as in
`results/stlc-seed0.jsonl`). 10^5 attempts per run, except `basaltTyped` on the base code: 10^4
(the largest power of ten that completes, see above).

- Base code: `basaltTypedSized` passes both properties at 10^5 attempts; `basaltTyped` passes both at
  10^4 (at 2·10^4 it exceeds 20 GB, above).
- Under each of the two strategies, the failures found are exactly the 20 (mutation, property) pairs
  of `etna.toml`'s task list: none missing, none extra. Median tests to the failure: 148
  (`basaltTyped`) and 149 (`basaltTypedSized`); the most is 30495 (`shift_var_leq` / MultiPreserve) under
  `basaltTyped` and 2693 (`shift_var_all` / SinglePreserve) under `basaltTypedSized`.

### Basalt's backends

`<generator><Mode>`, for each Basalt generator above and `Mode` one of `Plain`, `Bytes`, `Random`,
`Fuzz`, `FuzzCmp`, `Hybrid`, `HybridCmp`, runs the property `<generator>/<property>` under one of
Basalt's backends (Basalt's `fuzz-run/README.md`; the list is `basalt/BasaltStlc/Modes.lean`'s): `Plain`
is random testing in the uninstrumented `basalt_plain`, `Bytes` Basalt's byte-level decoder on random
bytes there, and the others run in the fuzz executable `basalt/fuzz-run/basalt_fuzz` (random testing
with coverage counted, coverage-guided fuzzing with libFuzzer, with `--cmp`, `--hybrid`, or both). The
fuzz executable is built by Basalt's `fuzz-run/build.sh` with the workload as the code under test:

```
cd basalt
FUZZ_PKG=. FUZZ_EXE=basalt_fuzz FUZZ_UNDER_TEST=.. .lake/packages/basalt/fuzz-run/build.sh
.lake/build/bin/etna_basalt STLC active <property|all> basaltNaiveFuzz [--seed N] [--attempts N]
```

Such a build (`-Kfuzz=1`) compiles the workload with SanitizerCoverage into `.lake/build-fuzz`, in
both packages, so the ordinary build is left as it was. Unlike the in-process strategies, a
`<generator><Mode>` run has no test budget unless `--attempts` is given (the experiment's timeout
stops it), and `--attempts N` becomes the backend's `-runs=N`. `size` is `null`. The `sample`
capability (`basalt/etna-measure.py`, `basalt/measures.py`) measures what such a strategy generates
on the unmutated workload.

## Findings about ETNA's STLC workload

No defect in ETNA's STLC workload itself was found (unlike BST, where the Coq metamorphic
properties compare trees by shape, and the `union_6` task cannot be found). The findings are about
quantifying the mutants (proofs on the `bug-quantification-proofs` branch):

- Every STLC mutant has only a **partial** blind bug predicate `b` on unrestricted terms (8 partial,
  2 exact on the 30,000-term checker population: `shift_var_leq` and `subst_abs_no_shift`, and even
  those have proved `incompWitness` terms in `B ∖ b` under nested parallel beta-reductions).
- Every STLC mutant's claims are **2.5×–5.3× larger** than the correct-code library `STLC/Lib`
  (1,148–2,438 vs 456 lines), because ruling out non-local cancellation across parallel
  beta-reductions from a static input predicate is much harder than proving type preservation
  directly.

## Proofs

The branch [`bug-quantification-proofs`](https://github.com/alpaylan/etna-lean-stlc/tree/bug-quantification-proofs)
adds the correct-code library (`EtnaLean/STLC/Lib/`), the per-mutant blind predicates and claims
(`EtnaLean/STLC/Claims/<m>/`) and `PROOFS.md`.

## Open questions

- **Seeds.** The `solve` step passes etna-cli's per-trial `${seed}`; the campaign in `results/` used
  seed 0 (`--seed 0`), so etna-cli trials do not reproduce the campaign rows unless run with that
  seed by hand.
- **Attempts.** The `solve` step uses the runner's default `--attempts 200000` and relies on
  etna-cli's timeout; the campaign used `--attempts 100000`.
- **Base runs.** With no mutation, etna-cli runs the correct code (marauders `reset_all`), which is
  also `active`; no separate `Sf` variant exists.
- **Witnesses are not consumed yet:** no `test`/`shrink` capability reads them.
