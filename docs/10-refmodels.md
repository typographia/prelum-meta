# 10 — Reference models and the gate

Status: **working notes**.  The rules are in `docs/04-roadmap.md`; this file is
how the reference side of the comparison is built and how to extend it.

## Why a second set of specs

`prelum/spec/*.allium` describes Prelum: one rule, one obligation, one test in
`crates/`.  Those tests check that the code does what the spec says.  They
cannot check that the *spec* is right, because both sides were written by us.
When the DVI writer was built, four beliefs about TeX turned out to be wrong —
glue is rounded as a running total, `\ ` is not a blank, the DVI buffer is
16,384 bytes in TeX Live rather than 800, and `right` does not set `w`.  A port
test written from the same belief would have passed in every case.

So `prelum/spec/ref/` describes the reference programs instead, and its tests
run the real binaries.  A rule there is a claim about `pdftex`, `dvitype` or
`tex.web`; the test is evidence.

| File | Source of record | What it models |
|---|---|---|
| `ref/tex-web.allium` | `tex.web` | what a box list becomes: movements, glue, fonts, rules, page counts |
| `ref/pdftex.allium` | `pdftex.web`, `tex.ch` | the wrapper: which file a run writes, where the page number comes from, what a failure leaves, where the transcript goes |
| `ref/dvitype.allium` | `dvitype.web` | the reader the probes parse: what a register means, when it is set, what a line claims |
| `ref/tangle.allium` | `tangle.web` | the program `web2rust` reads: where a module's text lands, what happens to a macro, where the program body ends |

Not modelled: the macro language, the paragraph breaker, maths.  Those are
modelled in the port's own specs, where the obligation is about our code.

## The harness

`prelum/tools/prelum-refgate` is a workspace crate with no dependencies and no
knowledge of Prelum.  It runs the three tools and reads their output:

```rust
match pdftex_dvi("\\pdfoutput=0\n\\shipout\\hbox{x}\n\\end\n").or_skip("pdftex") {
    Some(dvi) => { /* ... */ }
    None => return,          // pdftex is not installed: nothing to check
}
```

`Run<T>` has three cases on purpose.  `Skipped` means the tool is not on the
path, and the test returns.  `Failed` means the harness itself broke — a
scratch directory that cannot be made, a probe that no longer compiles — and
`or_skip` panics.  If both were `None`, a broken probe would quietly turn the
gate into a no-op, which is the failure mode a gate exists to prevent.

`pdftex()` keeps the exit status in `Output` instead of failing on it: whether
a document errored is a fact some tests assert.  `pdftex_interaction()` exists
because `batchmode` suppresses the terminal stream, so a test about the
transcript has to ask for `nonstopmode`.

`ops()` is a second DVI reader, written for the gate and never shared with the
writer: checking what the writer wrote with the writer's own parser proves
nothing.  It was wrong on its first draft — every opcode from `nop` (138)
onward shifted by one — and the first run of the tests caught it.  The `bop`
also carries eleven four-byte fields, not ten: the ten `\count` registers and
the location of the previous `bop` (tex.web:12735).

## Writing a rule

1. Pick a fact whose only explanation is the modelled behaviour.  "The second
   movement is parameterless" is checkable; "the DVI is correct" is not.
2. Find the line in the source of record and cite it as `file.web:NNNN`.
3. Write the rule in `spec/ref/<program>.allium` with `when`, `requires` and
   `ensures`.  Allium takes bare names as trigger arguments and fails the check
   on an entity nothing reads, so describe the run in a comment instead of
   declaring it.
4. `allium check spec/ref/<program>.allium` — exit 0, and `allium plan` lists
   the obligations (`rule-success.X`, `rule-failure.X.1`).
5. Write the test in `tools/prelum-refgate/tests/<program>.rs`, named
   `rule_success_x` / `rule_failure_x_1`.
6. `python3 tools/check-refspec.py` — every citation resolves and every
   obligation has a test.

A document used by a test should make the fact the only explanation.  The
tests here use `\shipout` with a bare box rather than a page of text, so a
failure names one mechanism instead of three.

## Parity

`crates/prelum-cli/tests/parity.rs` is where the two halves meet: it runs
`pdftex` and the port on the same document and compares the page's commands
and operands.  Byte offsets are ignored — the preamble comment is a different
length — but the sequence and every operand must agree.

The document sets everything the breaker reads, because the port starts at
iniTeX and `pdftex` preloads plain; the `pdftex` side then turns off the three
things plain does that the port does not: `\pdfoutput` (set to 0), the page
number (`\count0=0`, with `\output={\shipout\box255}` so nothing advances it)
and `\pagebody`'s `\vbox to\vsize`.

Twelve documents cover the mechanisms the writer has: a paragraph, rules with
a raised box, `\cleaders`, negative kerns, an hbox page, a `\special`,
`\vadjust`, a `\mark`, two pages in one run, a vertical rule leader, a
discretionary, and a vlist kern.  The comparison walks every page, so a
document that fires twice is compared twice.

Two of them paid for themselves immediately:

- **`\cleaders`**: the writer added the glue to the cursor twice after a
  leader run, because tex.web jumps to `next_p` and skips `move_past`
  (tex.web:12477).  The existing unit tests had put the leaders last in the
  box, where nothing looks at the cursor afterwards.
- **a vertical rule leader**: `fin_rule` adds the glue to `cur_v` before it
  emits the `put_rule`, and a `put_rule` grows upward from the current point,
  so the rule covers the glue (tex.web:12601).  The port put the rule where
  the cursor stood, one glue too high; the unit test read the rule's size but
  not its position, so it passed either way.

## Where this sits in the migration

The migration skill's last step is parity: run the reference and the port on
the same input and diff.  The gate makes the reference side of that diff a
checked artefact rather than an assumption.  Two of the skill's other steps
are affected:

- **Step 2 (bakeoff) is deleted** for this project — see
  `prelum/migration/RULEBOOK.md` §0.  Its replacement on the reference side is
  this directory: instead of picking a translator by comparing outputs, we
  pin what the outputs mean.
- **Progress is counted in obligations**, as the skill asks.  `allium plan`
  gives the denominator, `tools/burndown.py` gives the numerator for every
  spec at once (1,008/1,008 at the time of writing, the reference models
  included), and a rule without a test is visible as a `MISS` line rather
  than as a paragraph.

The reference models are deliberately small.  They cover what the four gates
observe — the token stream, the box list, the DVI bytes, the transcript — and
stop there.  A model of the whole engine would be a second port, and would
have to be checked against the first.

## Current coverage

| Spec | Rules | Obligations | Tests |
|---|---|---|---|
| `tex-web.allium` | 6 | 10 | `tests/tex_web.rs` |
| `pdftex.allium` | 4 | 7 | `tests/pdftex.rs` |
| `dvitype.allium` | 4 | 4 | `tests/dvitype.rs` |
| `tangle.allium` | 3 | 4 | `tests/tangle.rs` |
