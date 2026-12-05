# What to borrow from rtcl

`local/rtcl` is our own Tcl interpreter. It is not a TeX reference — it is a
reference for **how to make an interpreter fast without changing its
observable behaviour**. The TeX core in Prelum faces the same three problems
rtcl solved, so this note records the transferable parts and, just as
importantly, the parts that do not transfer.

Primary source: `local/rtcl/ARCHITECTURE-PERF.md` (a post-mortem with measured
numbers), `bench/BASELINE.md`, and `docs/PRODUCTION.md`. Read them before
optimising anything in Prelum; the *method* is the deliverable.

## The five transferable lessons

### 1. Two engines, byte-identical, always

rtcl keeps a tree-walk interpreter and a bytecode VM and gates every
optimisation on a differential sweep: the same script, both engines, identical
output. Divergences are either fixed or recorded as an explicit class.

Prelum has exactly the same need, and it is stronger than a unit-test suite
because it survives refactors:

| rtcl | Prelum |
|---|---|
| tree-walk vs bytecode VM | **cold** path (no cache) vs **warm** path (memoised paragraph/box/page) |
| `judge/` 87 cases + `judge/probes/` sweep | `trip.tex` + corpus tiers T0–T4 |
| "byte-exact modulo recorded divergence classes" | "byte-identical DVI/XDV, and identical SVG scene tree" |

The incremental architecture (`docs/01-architecture.md`) is a *cache*, and a
cache is only correct if the uncached path still exists and still agrees. So:
build the cold path first (M1–M3), and treat the warm path as an optimisation
that must produce byte-identical output. Do not let the cache become the only
implementation — that is how incremental systems lose correctness.

This also gives the incrementality tests something to compare against: run
every corpus document twice, `--no-cache` and `--cache`, and diff.

### 2. Slots, not name-keyed maps

The single biggest measured win in rtcl (E2, `ARCHITECTURE-PERF.md`) was
replacing `HashMap<String, Value>` per frame with **dense slots**, with the
compiler building a per-proc locals table. Measured: `proc_fib` 3.0× → 1.8× vs
`tclsh`, `decomp_var` 2.7× → 1.8×.

TeX's equivalent hot path is register and parameter access:

| rtcl | Prelum |
|---|---|
| `LoadLocal slot` / `StoreLocal slot` | `\count`/`\dimen`/`\skip`/`\toks`/`\box` registers as dense `Vec` indexed by register number |
| param binding one map insert per arg | macro parameter `#1..#9` bound into a fixed-size frame array, not a map |
| `\advance` in place, single lookup | `\advance`/`\multiply`/`\divide` = one slot lookup, mutate, no re-lookup |
| `upvar`/`global`/`variable` degrade slots → map | `\afterassignment`, `\globaldefs`, `\countdef` aliasing → keep the alias table, resolve to a slot once at `\countdef` time |
| `info locals` needs names | `\showthe\count5`, `\meaning`, `\tracingall` need names → keep a name→slot table *alongside* the slots, never as the access path |

Two structural points that matter more than the constant factor:

- **The register number is already an index.** TeX's `\count` family is
  `0..=255` plus `\countdef` aliases. There is no reason for a hash map
  anywhere on that path. Same for `\catcode` (256 entries), `\lccode`/
  `\uccode`/`\sfcode`/`\mathcode`/`\delcode` — all dense tables by
  construction.
- **Control-sequence interning.** Every `\foo` becomes a `Cs` id at token
  creation time; `eqtb` is a dense array indexed by that id. That is the same
  shape as rtcl's `Rc<str>` namespaces + `cmd_cache`: intern once, compare
  `u32`, never `memcmp`.

### 3. Epoch-validated caches, invalidated by a counter

> **Superseded in part (2026-11-01).**  For *layout* we chose content-addressed
> memoisation instead (`docs/01-architecture.md`, spec §11.2): the dependency
> graph comes from digests rather than from hand-maintained mutation sites, so a
> new dependency cannot be forgotten.  Epoch counters still apply where a value
> cannot be digested cheaply — the token cache keyed by a `\catcode` generation
> is the one that survives.  The reasoning below is kept because it explains
> *why* the generation counter exists and what it must guard.

rtcl's command-resolution cache (`cmd_cache[(namespace, name)] ->
CachedCmd{gen, target}`) bumps a **generation counter** at every mutating
site (35+ of them) instead of trying to enumerate what each mutation
invalidates. One `u64` compare on the hot path; stale entries simply miss.

Prelum's caches need the same discipline, because TeX mutates global state
everywhere:

| rtcl | Prelum |
|---|---|
| `cmd_cache` generation bump on `proc`/`rename`/`namespace` mutations | **macro definition epoch**: `\def`/`\let`/`\chardef`/`\mathchardef`/`\catcode` bump it; a memoised expansion referencing an old epoch misses |
| `statics` write-back via `Rc::make_mut` (caching the def goes stale — caught by unit tests) | `\global` assignments inside a group; `\everypar` redefinition mid-document |
| `parse cache` keyed by script text | **token-list cache** keyed by (file, byte range, catcode-state digest) |

The catcode state is the analogue of the namespace: the same bytes tokenise
differently after `\catcode` changes, so the cache key must include a digest
of the catcode table (or an epoch that the catcode table owns). This is
exactly the bug class rtcl's generation counter exists to prevent, and it is
the one that will bite a naive `\input` cache.

The corollary from rtcl's own notes — *"caching the def goes stale; the
statics unit tests caught it"* — is worth taking literally: write the test
that redefines a macro between two identical paragraphs, and assert the
outputs differ.

### 4. Gate expensive work behind a flag that is normally false

`F1` in rtcl: `call_proc` built an execution-trace context (7-arm probe chain,
two `String` allocations, a stack push) on every call, for a value only read
when `exec_traces` is non-empty. Gating it behind `traced_entry` was worth
~20% on the dispatch loop.

TeX has a direct equivalent and it is a big one: **error context
construction**. When an error is reported TeX builds `\errorcontextlines`
worth of the input stack, macro call trace, and the current line — every
level, every time. In a batch compile with no errors this is pure dead work.
Build it lazily, on the error path, from a cheap ring buffer of (cs id, input
position) pairs. Same for `\tracingall`/`\tracingmacros` output.

The general rule: a feature that only matters when a *diagnostic* is on must
not appear on the hot path, not even as an `if` that computes its own
arguments.

### 5. Measure the decomposition before choosing the optimisation

The rtcl doc opens by disproving its own roadmap: the assumption was that
`ControlFlow` allocations dominated the call path; the probes showed the call
machinery was 1.6× and **name-keyed binding was 7×**. The E-series, D-series,
C and F were then chosen from measurements, and each entry records the number
it moved.

Prelum will have its own wrong intuitions. The likely candidates, in the order
we should *measure* rather than assume:

1. token creation / catcode dispatch in the expansion loop,
2. hash lookup of control sequences (if interning is not done well),
3. font metric lookup per character,
4. glue arithmetic in the paragraph breaker,
5. box/vlist node allocation churn.

Do not start with a JIT, a faster hash, or `unsafe`. Start with
`perf record` on `trip.tex` and on one TikZ figure, and write down the
decomposition before touching code — the same way `ARCHITECTURE-PERF.md`
does with its per-call microsecond table.

## What does not transfer

- **The JIT plan.** rtcl's `HANDOFF §5` JIT (per-proc wasm modules) works
  because a Tcl proc is a closed unit with a fixed signature. A TeX macro is
  not: `\expandafter`, `\csname`, `\futurelet`, `\catcode` and
  `\everypar` mean the *token stream itself is the program*, and the meaning
  of the next token depends on mutable global state. There is no safe
  whole-body compile. What can be compiled is narrower and should be treated
  as a separate project: `\def` bodies with no conditionals, no
  `\expandafter`, no parameter scanning — i.e. the pgf/TikZ inner loops,
  which is precisely where the time goes. Measure first.
- **The tree-walk/bytecode duality as a performance strategy.** rtcl keeps
  two engines partly to keep one honest. Prelum should keep a *cold path* for
  correctness, but the cold path is the real implementation, not a slow twin
  kept only for testing.
- **The judge corpus methodology in detail.** rtcl's differential sweep is
  over an error-message protocol (`errorInfo` framing) that TeX does not have
  in the same shape. Prelum's differential target is the *output bytes*, not
  the diagnostic text (see `docs/02-acceptance.md`).

## Concrete first application

The first place these lessons bite is M1 (boxes + SVG for plain TeX). Before
writing the paragraph breaker:

1. Build the register/catcode/eqtb tables as dense arrays from day one; do not
   prototype with maps and "optimise later" — the shape of the access path
   decides the shape of everything above it.
2. Put the catcode epoch in the token-cache key from the first commit.
3. Write the cold/warm differential harness before the cache exists, so that
   the cache can be added without a correctness argument.
