# 06 — web2rust: translating the WEB sources

Can we translate `tex.web` / `pdftex.web` / `xetex.web` into Rust mechanically
instead of hand-porting them?  **Yes — and we should, but as an oracle, never as
the product.**  This note records the measurements behind that answer.

## The front half already exists

`tangle` is in every TeX Live.  WEB → plain Pascal is a 30 ms command, no
arguments, no change files:

    tangle tex.web      -> tex.p       6,122 lines   356 KB   (0.03 s)
    tangle pdftex.web   -> pdftex.p   11,773 lines
    tangle xetex.web    -> xetex.p     9,741 lines

TeX Live's `.web` files are **already fully changed**: applying
`pdftexdir/pdftex.ch` on top of `pdftexdir/pdftex.web` fails with
`! Change file entry did not match` because the changes are in the `.web`
already.  So web2rust does not need to implement WEB's change-file algebra at
all — a whole class of tooling disappears.

What comes out is dense Pascal with the WEB module numbers preserved as
`{123:}` comments.  That is the single most useful property of this path: every
statement can carry `// web 123` and trace back to the literate source.
c2rust cannot do that, and neither can a hand port.

## The Pascal surface (tex.p, measured)

| Construct | Count | Note |
|---|---|---|
| lines | 6,122 | vs 25,010 lines of `tex.web` — the prose is 3/4 of the file |
| `procedure` / `function` | 277 / 76 | |
| `goto` | 448 | |
| `label` declarations | 87 | numeric, block-local |
| **non-local** `goto` | **1** | `procedure jumpout; begin goto 9998; end` |
| `goto 9999` | 5 | |
| `case` | 107 | |
| `with` | 0 | the one line that contains `with` is a string |
| `record` | 5 | incl. the `memoryword` variant record |
| `packed` | 16 | |
| `div` / `mod` | 99 / 72 | |
| `chr(` / `ord(` | 20 / 33 | |
| `^` (pointer deref) | 179 lines | all of them the `f^` file-peek idiom |
| `set of` | 0 | |
| `nil` | 0 | |
| program-level `var` block | 106 dense lines | the entire global state |

Those are lines that contain the construct, so comments and strings count.  The
tool counts tokens instead, and agrees where it matters: `web2rust decls
tex.p` reports 280 procedures, 76 functions, 27 of them `forward`, and 1,285
module markers.  The markers are not one per module number: `tangle` writes
the body of a module reference at every use, so `{404:}` appears eight times
in `tex.p` and 1,232 distinct numbers cover the 1,285 spans.  They nest or
sit side by side, never partly overlap, which is what the lexer's stack of
open markers relies on.

Three of these numbers are why this is *easier* than C → Rust:

1. **TeX has no pointers.**  Memory is `mem: array[0..30000] of memoryword`,
   and everything is linked by integer indices (`link(p)`, `info(p)`).  The
   ownership and aliasing problems that make c2rust output unreviewable do not
   exist.  The 179 `^` sites are all `f^` = "current byte of this file".
2. **There is exactly one non-local `goto`.**  Every fatal path in the engine
   funnels through `jumpout`, which does `goto 9998` to the end of the main
   program.  In Rust that is one `Result<(), Fatal>` unwinding out of the main
   loop — not a `longjmp` shim.  (Tectonic, which keeps the C, still needs
   `setjmp` at its API boundary; `xetex-engine-interface.c` carries a long
   comment about aarch64/musl link failures caused by it.)
3. **No `set of`, one `with`, no `nil`.**  The Pascal subset that needs
   lowering is small enough to enumerate exhaustively.

## The four paths

| Path | Artifact | Measured size | wasm | Verdict |
|---|---|---|---|---|
| A. hand port | `refs/engines/texres` (ratex) | 256k lines Rust | yes | years of work, and it diverges silently |
| B. keep the C | `refs/engines/tectonic` | 40.1k lines of `xetex-*.c` (web2c output, hand-maintained), 532 `goto`s | via Emscripten | works today; a C core in the middle of a Rust project |
| C. WEB → C → c2rust | generated Rust | ~60k lines, mostly `unsafe` | `setjmp` is the blocker | oracle only |
| D. WEB → Rust | generated Rust | ~40k lines | yes | oracle + spec, wasm-clean |

Path B is the one that actually ships today, and it is worth respecting: a
whole project lives on the web2c output, hand-patched for a decade.  Its lesson
is that the C is *maintainable*, not that it is *good*.

Path D beats C on exactly the three points above: no `setjmp`, no `unsafe`
pointer graphs, and `// web N` traceability.

## Why it cannot be the product

1. **The state shape is the engine.**  Prelum exists because TeX's global
   mutable state prevents paragraph-level memoisation, multiple instances in
   one process, and any `&self`/`&mut self` separation.  A faithful translation
   reproduces `mem`/`eqtb`/`save_stack` exactly, so it reproduces the problem.
   You cannot incrementally optimise a translation whose every function takes
   the whole world mutably.
2. **The error model is "abandon and restart".**  `goto 9998` is a clean
   translation target, but the semantics it encodes — throw away the current
   paragraph, resume at the top of the main loop — is not what a scene IR wants.
   Prelum wants an error *node* in the output, not a lost page.
3. **It emits DVI.**  You would still write dvisvgm, which is the part we
   already decided is the product path.
4. **Forty thousand lines nobody wrote.**  Every Rust engine that matters is
   reviewed code.  Generated code is a liability the moment it needs a change,
   and it will need changes (fonts, `\special`, `\pdfsavepos`).

## Why it is still worth building

1. **A differential oracle at IR granularity.**  This is the rtcl lesson
   (`docs/05-rtcl-notes.md`): a second implementation that must agree.  The
   `pdftex` binary gives you DVI bytes and nothing else.  A translated engine
   gives you `mem[]`, `eqtb`, the save stack and the node lists after *every
   module* — so a divergence is reported as "module 1023, `link(cur_list)`
   differs" instead of "byte 4711 of the DVI differs".
2. **Specification queries.**  "What exactly does `\advance` do when
   `\globaldefs=2` inside a group?" is answered by reading translated code with
   module numbers, not by reading prose and guessing.
3. **Primitive and table extraction.**  The `\pdf*` primitive list, the eqtb
   layout, catcode semantics, the `\parshape` limits — all enumerable
   mechanically instead of transcribed by hand.
4. **One translator, five engines.**  `tex`, `etex`, `pdftex`, `xetex`, and if
   we ever want them, `metafont`/`metapost`, are the same language.  The
   translator is written once.
5. **A wasm-clean compatibility build.**  If we ever need "run this document
   exactly like pdfTeX" in a browser, path D is the only one that gets there
   without Emscripten.

## Licensing: the design that makes it a non-issue

The output is a **derivative work of `tex.web`** (Knuth's licence) and can
never be linked into an MIT/Apache product.  So:

- `tools/web2rust` is **ours** (MIT/Apache): it is a translator, not a copy.
- Its **output is generated into `target/` and never committed.**  A user who
  wants the oracle runs `cargo xtask oracle`, which tangles
  `refs/engines/texlive-source/texk/web2c/tex.web` from their own checkout.
- The oracle crate is never a dependency of `prelum`; it is a dev-dependency
  built behind a feature flag, and it is not published.

This keeps `docs/03-licensing.md` rule 2 intact: we ship no TeX source, and we
link no GPL/Knuth code.

## What crosses the boundary

"Not part of the product" is not the same as "tells us nothing".  The line is
between **observations** and **code**:

| Stays outside | May cross (re-derived, not copied) | Never crosses |
|---|---|---|
| the generated Rust | primitive names, arities, eqtb slots -- functional interface facts | translated source, verbatim or paraphrased |
| the oracle binary | module numbers and the module graph, used as a map of the spec | WEB comments and prose (that is Knuth's text) |
| the `tangle` output | DVI bytes, box dumps, error-message shapes -- outputs of a program | `@d` macro bodies |

The rule of thumb: a fact we could have measured from the running `pdftex`
binary is fair game, and so is a fact we re-derive from the specification; an
*expression* is not.  Primitive names are the interface, not the implementation.

## Two oracles, not one

Worth stating plainly, because it changes what the oracle is *for*:

- `pdftex` (the C binary) is ground truth for **behaviour**.  It is what users
  actually run, including every TeX Live patch.  Prelum must match it.
- The translated Rust is ground truth for **state**.  It is the same source as
  `pdftex`, so it is *not* independent evidence about what TeX does -- it is a
  white box that can say "at module 1023, `link(cur_list)` is 4711".

That gives a two-step check, and each step validates something different:

1. translated-Rust **vs** `pdftex` binary -- same DVI bytes?  This validates the
   *translator*, not TeX.
2. Prelum **vs** translated-Rust -- same internals at module *N*?  This localises
   Prelum's bugs to a module, which the black box cannot do.

Prelum and the translation are genuinely independent implementations of the same
specification, so a disagreement between them is real information.  The
translation and `pdftex` are not independent -- which is exactly why step 1 is a
cheap sanity check rather than evidence.

## Design sketch

    tools/web2rust/
      src/lexer.rs   the Pascal lexer, recording the module each token came from
      src/decl.rs    the declaration index: every procedure and function
      src/pascal.rs  the statement parser for the subset tangle emits
      lower/         type lowering: subranges, memoryword, packed arrays  (next)
      emit/          Rust emitter                                        (next)

The first three are in place.  `web2rust modules tex.p` lists the 1,285
module markers with their lines and sizes; `web2rust decls tex.p` lists all
356 routines with the module each starts in, whether it is `forward`, and its
parameter list as written; `web2rust stmts tex.p` parses every body and
reports the statement count of each.  The lexer has no dependencies and the
tests run `tangle` when it is on the path, so the index is checked against
the real `tex.p` rather than a fixture.

The parser is recursive descent and yields one tree per routine, every
statement carrying its module.  Four things in `tex.p` decide its shape:
`case ... of ... end` also ends with `end`, so `end` cannot be taken as the
end of a `begin` without knowing which construct is open; a statement can be
empty (`then ;`, `others:;`), so the empty statement consumes no token; a
`write` argument carries an optional `: width : decimals` that is not an
expression operator; and a real literal (`0.0`, `3.141592653`) is kept as
written rather than as a float.  Measured: 356 routines, 15,771 statements,
and no routine declares another.

1. **Do not reimplement WEB.**  `tangle` exists, is stable, and its output is
   the *changed* program.  Take `tex.p` as the input language.
2. **Types.**  Subranges become newtypes (`0..65535` → `Halfword(u16)`),
   `memoryword` becomes a Rust enum over the variant record, `packed array`
   becomes `[u8; N]`, `file of` becomes `&mut dyn Read`.
3. **Control flow.**  Block-local numeric labels become labelled blocks:
   forward `goto 10` → `break 'l10;`, backward → `continue 'l10;`, both to the
   same label → `loop { if first { first = false } else { ... } }`.  The single
   `goto 9998` becomes `return Err(Fatal)` propagated to `main`.
4. **Traceability.**  Every emitted statement carries `// web <module>` from the
   `{n:}` comment tangle preserves.

Effort: roughly 10–15k lines of tool for ~40k lines of output, against 256k for
a hand port.  And the output is an oracle, not a product.

## Decision

- **W2, not now.**  An oracle with nothing to diff against is worthless, and
  M1 (boxes + DVI for plain TeX) is what gives us something to diff.
- **Exit criterion for W2:** `web2rust tex.web` produces a binary that passes
  `trip.tex` byte-identically against `pdftex`, and can dump `mem`/`eqtb`
  after a chosen module number.
- **First step:** write the Pascal → Rust emitter against `tex.p` directly.
  No WEB parsing in v1 — that removes the hardest parsing problem and keeps
  module numbers as comments.

## A note on what this says about Prelum's shape

The fact that a 6,122-line Pascal program *is* TeX is the best available
argument for Prelum's layering: the 6k lines are the **semantics**, and
everything we are adding — the scene IR, the target layer, the memoisation — is
outside them.  web2rust is how we check that we got the 6k lines right without
pretending to have rewritten them.
