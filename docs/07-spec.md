# 07 — Prelum specification

Status: **normative draft**.  Where this document conflicts with `docs/00`–`docs/06`
(design notes), this document wins.  `MUST`/`MUST NOT`/`SHOULD` are used in the
RFC 2119 sense.

Version 0.1 targets **TeX Live 2025**: pdfTeX 1.40.28 and XeTeX 0.999997.

## 1. Identity

Prelum is a typesetting engine that implements the **semantics** of pdfTeX and
XeTeX and produces **SVG**.  It is not TeX, is not derived from TeX's source,
and does not use the name.

Three references, three different jobs:

| Reference | What it decides | Licence | How we use it |
|---|---|---|---|
| **pdfTeX** | the primitive semantics, the box/page model, TFM + Type1 fonts, the DVI contract | Knuth + GPL-2.0 | behavioural: `tex.web` as specification, the `pdftex` binary as oracle |
| **XeTeX** | Unicode input, OpenType shaping, the `\XeTeX*`/`\Umath*` surface, the MATH table | XeTeX licence | behavioural |
| **TeXmacs** | the box model as a *data structure*: logical vs ink bounds, and a source path on every box | GPL-3.0 | behavioural (see §3.3, §6.3) |

LaTeX is not a reference: it is **input**.  Prelum executes `latex.ltx` and the
packages from a TeX Live tree, exactly as any engine does.

## 2. Compatibility statement

2.1 A Prelum run MUST be **indistinguishable from the corresponding pdfTeX or
XeTeX run** in every observable that §9 defines: the transcript (log), the DVI
bytes (pdfTeX personality), and the typeset geometry.

2.2 "Indistinguishable" is not a claim about implementation.  Prelum MUST NOT
reproduce TeX's internal data structures, its memory layout, its error recovery
by `longjmp`, or its single-instance assumption.  §7 and §10 deliberately
diverge from TeX there, and those divergences are not compatibility failures
because they are not observable.

2.3 Where pdfTeX and XeTeX disagree, the **personality** decides (§5).

2.4 **Dependencies.**  Prelum prefers reusing a crate over writing its own for
anything that does not decide *where things go*: OpenType table parsing
(`skrifa`/`read-fonts`), shaping (`rustybuzz`), citation formatting
(`hayagriva`).  Layout, line breaking, page building and the scene are ours.
Every dependency MUST build for `wasm32-unknown-unknown` with no C toolchain
and without requiring threads; a crate that fails that is replaced, not
feature-gated away.

One exception, and it is the one case where a C library is the point: **Lua**.
A LuaTeX document runs chunks that are not TeX at all — pgf's `graphdrawing`
library is Lua — and no rewrite of the engine supplies that.  `prelum-lua`
therefore links `mlua` (vendored Lua 5.4) behind the `lua` feature, which is
declared for native targets only: on `wasm32` the crate compiles to the same
API with `Error::Unavailable`, and the engine's own crate graph is untouched
because `\directlua` reaches it through a `LuaSource` trait.  The rule above
still holds for every crate the engine itself uses.

## 3. Scope: the primitive surface

### 3.1 Counts (measured from the pinned WEB sources)

| Engine | Primitives | Composition |
|---|---|---|
| TeX82 (`tex.web`) | 325 | the base |
| e-TeX (`tex.web` + `etex.ch`) | 403 | +78 |
| pdfTeX (`pdftex.web`) | **549** | +146: 139 `\pdf*`-prefixed, plus font-expansion codes `\efcode`, `\lpcode`, `\rpcode`, `\tagcode`, `\kn*code`, `\shbscode`, `\stbscode` |
| XeTeX (`xetex.web`) | **497** | +94: 65 `\XeTeX*`-prefixed, the `\Umath*` family, `\Ucharcat` |

Both personalities MUST implement the 403 TeX82+e-TeX primitives exactly.  The
engine-specific remainder is classified in §3.2.

### 3.2 Classification rule

Every primitive MUST be in exactly one class:

- **S — semantic.**  It changes box geometry, spacing, line or page breaking,
  font selection, the expansion state machine, or the document state
  (`\label`, `\write`, `\mark`, counters).  MUST be implemented exactly.
- **R — recorded.**  It configures a container format that SVG does not have
  (compression, object numbering, encryption, PDF version).  MUST be accepted
  without error, recorded on the document, and MUST NOT change layout.
- **A — annotation.**  It attaches non-drawing information to a position or a
  box (`\pdfannot`, `\pdfstartlink`, `\pdfdest`, `\pdfoutline`).  MUST be
  recorded with its geometry and emitted into the scene (§6).
- **X — rejected.**  Explicitly unsupported.  MUST produce a warning, never a
  silent no-op and never a hard error.

A package that uses an **R** primitive MUST load and typeset normally.  A
package that uses an **X** primitive MUST still produce output; the warning is
the contract.

Of pdfTeX's 139 `\pdf*` primitives the measured split is **81 S, 43 R, 15 A**
— see §14, which exists because the name is a bad guide: `\pdfpagewidth`,
`\pdfsavepos` and `\pdfximage` look like container settings and are semantic.

### 3.3 The TeXmacs contribution to scope

TeXmacs is the reference for what a *box* has to be, not for what a primitive
does.  Its `box_rep` (`src/Typeset/boxes.hpp`) carries:

- **logical bounds** `(x1,y1)-(x2,y2)` and **ink bounds** `(x3,y3)-(x4,y4)`,
  kept separately — the ink box is what a renderer clips and what a diff
  compares, the logical box is what line breaking uses;
- a **source path** `ip`, mapping the box back into the document tree;
- eight primitive box kinds (`STD`, `STACK`, `CONTROL`, `MOVE`, `SCROLL`,
  `TEXT`, `SHORTER`, `BIG_OP`) and a `display(renderer)` device abstraction.

Prelum adopts the first two (§6.3) and the idea of a renderer abstraction (§8);
it does not adopt the class hierarchy — a data enum is what §7 needs.

## 4. Input model

4.1 `pdftex` personality: 8-bit input, `\catcode` table of 256 entries,
`\endlinechar` 13, CR/LF/CRLF all normalised to one `\endlinechar`.

4.2 `xetex` personality: UTF-8 by default, `\XeTeXinputencoding` for UTF-16;
the same catcode table applies to the decoded characters.

4.3 File lookup MUST be TeX Live compatible: `TEXMF`, `TEXINPUTS`,
`TEXMFDOTDIR`, `//` recursion, `texmf.cnf` key subset.  No kpathsea C
dependency; a `FileProvider` trait (§10.3).

4.4 The tokenizer MUST reproduce TeX's `\par` insertion rule, the
`\endlinechar`/`\everyeof` behaviour, and the state machine of `state`
(new_line / mid_line / skip_blanks / new_par) exactly — this is what `trip.tex`
tests, and it is where hand-written engines usually fail first.

4.5 **Format files.**  `\dump` writes a compact serialisation of engine state
(eqtb, macro bodies, catcodes, font table), versioned by an engine hash.  It is
a **cache, not a contract**: any release MAY invalidate it, and it is never
interchangeable with a TeX `.fmt` (those are memory images of `mem[]` and
`eqtb`, which we do not have).  The interpreter only ends the run
(`Stop::Dumped`); the host writes the bytes, so the core needs no filesystem.
The header names the format version, the engine identity and a checksum over
the payload, so a stale or damaged file is refused before any of it is applied.
`--format=prelude` stores token lists instead and re-executes them; it is slow
and exists for debugging.  A *reader* for pdftex's `.fmt` exists as a test
oracle only (`docs/08`, E6).

## 5. Personalities

5.1 A personality is a set of three values injected into one core (§8.1):
`CharModel`, `FontBackend`, `PrimitiveSet`.

### 5.2 Font formats: vector only

**Outlines are OpenType or TrueType, always.**  Prelum MUST NOT implement a
Type1 charstring interpreter, a PK bitmap font reader, or METAFONT.  Every
glyph drawn into the scene comes from an `OTTO`/`true`/`ttcf` outline table.

Metrics are a separate question, and the answer is measured, not assumed.
Comparing `cmr10.tfm` with `lmroman10-regular.otf` over ASCII
(digits, upper and lower case — 62 glyphs, identity mapping in both):

    max |width difference|   0.00045 em   (0.0045 pt at 10 pt)
    cause                    quantisation: TFM stores design-size/2^20,
                             OpenType stores 1/1000 em
    differing by > 1e-4 em   41 of 62

So substituting OTF metrics for TFM metrics is *almost* free: the error is
below what any human sees, and for a TikZ figure (short labels, coordinates in
points) it is irrelevant.  But it is **not zero**, and a 60-character line
accumulates ~0.3 pt — enough to change a break at a badness threshold.  That
is why:

- `xetex` takes metrics from the OpenType font (`hmtx`, `GPOS`, `GSUB`,
  `MATH`) — there is no TFM in that world anyway.
- `pdftex` MAY read a TFM **for metrics only** when the requested font name is
  a legacy name (`cmr10`, `ec-lmr10`).  A TFM is a 1 KB table of integers, not
  a font format; reading it costs ~400 lines and is the only way to keep the
  byte gates of §9.2.
- If the TFM is absent, Prelum MUST fall back to the OTF metrics and MUST say
  so once per font, because that is the run where line breaking may differ
  from `pdftex`.

### 5.3 Personalities

`pdftex`:
- fonts: TFM metrics (per §5.2) + OpenType outlines; `\pdfmapfile`/`\pdfmapline`
  select the outline file; `\fontdimen`, ligature/kern programs, extensible
  recipes MUST be honoured.
- primitives: 549, of which 146 pdfTeX-specific (§3.1).
- output contract: DVI (§9.2).

`xetex`:
- fonts: OpenType only — metrics and outlines both from the font, shaping,
  `\font` with `[file]` syntax, `\XeTeXfontname`, the MATH table for
  `unicode-math`.
- primitives: 497.
- output contract: XDV (same record format as DVI, §9.2).

5.4 A single build MUST contain both personalities, and they MUST share the
core.  Two engines that drift is the failure mode this design exists to prevent.

## 6. Box, page and scene model

### 6.1 Node model (semantic, TeX-compatible)

The node types are TeX's: `hlist`, `vlist`, `rule`, `glue`, `kern`,
`penalty`, `disc`, `whatsit`, `math`, `mark`, `ins`, `adjust`.  They MUST
be represented as a Rust enum, not as an index into a `mem[]` array (§7).

### 6.2 Page model

The page builder, `\output`, `\pagegoal`/`\pagetotal`, `\vsplit`,
`\insert` and `\mark` MUST behave as in TeX82.  Floating insertions and
double-column output routines are in scope because LaTeX and TikZ depend on
them.

### 6.3 Scene IR (product surface)

The scene is a flat, ordered list of ops.  Normative rules:

1. **Order is meaning.**  No reordering, no deduplication of drawing ops.
2. **Shape kinds are preserved.**  A `rect` is not lowered to a path; TikZ
   needs "this is a node" and byte parity needs `<rect>`.
3. **Text carries resolved metrics** (advance width, x/y offsets, the font
   identity), never "measure it later".
4. **Non-drawing ops are first class** (`Anchor`, `Annotation`, `PageBreak`,
   `Layer`).
5. **Every op carries a `SourceSpan`** — file, byte range, and the path into
   the document tree (the TeXmacs `ip` idea, §3.3).  This is what makes
   incremental re-rendering and error reporting possible; it is not optional.

### 6.4 Geometry

Bounds are logical *and* ink, per box, per §3.3.  The scene MUST expose both:
line breaking consumes logical bounds, comparison and clipping consume ink.

## 7. Architecture requirements

7.1 **No global mutable state.**  Two `Engine` instances in one process MUST be
independent, and MUST be usable concurrently from different threads.

7.2 **The core is generic over the personality**, not `dyn`-dispatched per
primitive.  Dispatch by a resolved index (§7.3), not by name lookup.

7.3 **Control sequences are interned.**  A `Cs` is a dense `u32`; the
equivalence table is a `Vec` indexed by it.  Name→id lookup happens once per
`\def`/`\let`/`\csname`, never on the hot path.

7.4 **Registers and catcodes are dense arrays**, not maps: `\count` 0–255,
`\dimen`, `\skip`, `\toks`, `\box`, `\catcode` 256, `\lccode`/`\uccode`/
`\sfcode`/`\mathcode`/`\delcode`.

7.5 **Errors are values.**  No `panic!`, no `longjmp` emulation.  Fatal errors
return `Result`.  Recoverable errors have two modes, because the difference is
observable and therefore a flag, not a preference:

- `--strict` (CLI default, and the only mode the byte gates of §9.2 run in):
  reproduce TeX exactly, including abandoning the current paragraph.  No error
  nodes.
- `--continue` (library default, i.e. the editor): never abandon; emit error
  nodes into the scene so the document still renders.  The transcript is then
  **not** claimed to match TeX, and §9.3 does not apply.

## 8. Rendering and targets

8.1 Three targets, over two IRs:

| Target | Input | Status |
|---|---|---|
| SVG | `Scene` (resolved) | product path |
| DVI / XDV | the page's **box list** (unresolved) | supported, `-T dvi` |
| PDF | `Scene` (resolved) | deferred (§14.6) |

8.2 `Scene → SVG` is the product target.  The writer is a dumb serialiser: no
layout, no measurement, no font access.

The writer has two **text modes**, and the default is text, not paths:

- **`--text` (default)** — `<text>` elements carrying the string, the anchor and
  the baseline, plus an embedded **woff2 subset** through
  `<style>@font-face{src:url(data:...)}`.  Selectable, accessible, small.
  SVG 1.1 `<font>`/`<glyph>` MUST NOT be emitted: it is deprecated and no modern
  renderer supports it (dvisvgm only emits it when `--font-format` is absent).
- **`--outlines`** — glyphs as paths in `<defs>` with `<use>`, which is what
  `dvisvgm --no-fonts` produces and what print workflows want.

Embedding MUST respect the font's `OS/2.fsType` embedding bits.  A font marked
restricted (fsType 2) is **not** embedded: the writer falls back to
`--outlines` for that font and warns once.  Embedding a restricted font is a
licence violation, and it is the only new licence question that emitting text
introduces.

The subset is built from the outlines, not from a file: the Type1 charstrings
are rewritten as Type 2 charstrings in an OpenType `CFF ` table, with a `cmap`
that maps each code the page sets to its glyph, and the tables are compressed
to WOFF2 in directory order.  The font is a thousand units to the em whatever
the source was, so a program in other units is scaled into that.  An OpenType
source, when there is one, is subset from its own tables instead; the
`fsType` check above is what that path needs and what this one already honours.

8.3 `page list → DVI/XDV` MUST serialise the box list, not the scene.  Byte
parity with `pdftex` requires TeX's exact op sequence — `set_glue` with an
explicit ratio, `push`/`pop`, `fnt_def` in definition order,
`right1..4`/`down1..4` movements — and a resolved scene has already flattened
all of that into absolute positions.  This is also why the page list MUST be
retained after lowering.

8.4 The DVI target MUST emit the same driver specials `pdftex` emits for
colour (`color`, `pdfcolorstack`), links and images, so that
`prelum -T dvi | dvipdfmx` and `dvisvgm` behave as they would after `pdftex`.
Anything with no special protocol MAY be dropped with a warning — but a silent
drop of colour is a bug, because the whole point of the target is that the
downstream pipeline works.  DVI MUST NOT be presented as the product path.

8.5 Both writers MUST be deterministic: identical input produces byte-identical
output, with no timestamps, no random ids, no hash-map iteration order.  For DVI
this is nearly free — the format has no clock.

8.6 **Coordinate conventions** follow `dvisvgm` where they are format, and
depart from it where they are product:

| | Convention |
|---|---|
| unit | `pt`, which is the big point (1/72 in) as it is to every renderer; a scaled point is multiplied by 72/72.27 on the way out, and `dvisvgm`'s `pt` is the same unit |
| decimals | 6 (matches dvisvgm, so no normalisation is needed when comparing) |
| y axis | y-down, SVG-native; `<text>` `y` is the baseline |
| bbox | **page box by default** (a stable canvas for an editor); `--bbox=min` reproduces dvisvgm's tight content box for the gates |
| y flip | applied during lowering, never as `scale(1,-1)` on a group (that flips text too, and every glyph then needs a counter-flip) |

8.7 **Glyph deduplication** is on by default and its scope follows the output
scope: `<symbol>`/`<use>` per page when writing one file per page, document-wide
when writing `--single-file`.  This does not violate "order is meaning": the
scene still holds one op per glyph; only the serialiser shares outlines.

## 9. Conformance

### 9.1 Levels

| Level | Name | Gate |
|---|---|---|
| C0 | plain TeX | `trip.tex`: transcript identical to `pdftex`'s, and DVI byte-identical |
| C1 | LaTeX2e core | `latex.ltx` dumped as a format; `article` documents DVI byte-identical |
| C2 | TikZ core | T1a (1,516 manual examples): structural equality; T2 (200): pixel equality |
| C3 | pgf libraries | T1b + T4 |
| C4 | XeTeX personality | T3 under `xetex`; T1a–T2 still pass under `pdftex` |

Levels are cumulative.  C2 is the acceptance milestone.

`docs/04-roadmap.md`'s M0–M7 are the **build order**; C0–C4 are the
**conformance levels**.  They are different axes and must not be confused:
M3 completes C0, M4 completes C1, M5 completes C2, M6 completes C3, M7
completes C4.  A milestone can be "done" while its level still fails — the
level is the gate, the milestone is the plan.

### 9.2 Byte gates

DVI/XDV output MUST be byte-identical to the reference for: `trip.tex`,
`plain.tex`, `latex.ltx` format dump, and `article` documents.  This is the
only byte-level gate; SVG is never compared byte-wise against a reference
because no reference emits our SVG.

**Can we drop DVI entirely?**  As a *product path*, yes — settled in §8.2.  As
a *gate*, dropping it costs more than it saves, for one reason: DVI is a
lossless, font-independent record of every layout decision (character codes,
kerns, glue ratios, rules, movements) with no rendering in the loop.
Comparing our SVG to `dvisvgm`'s SVG instead conflates *layout* with *glyph
extraction*, and when the pixel diff fails you cannot tell which one broke.

The costs are small and bounded: a writer is ~2k lines, a reader ~1.5k.  The
cheaper variant — our own layout dump as the comparison format, with a DVI
*reader* in the harness and no writer — is viable and saves the writer, but
then the gate needs a normaliser and stops being a single `memcmp`.

Decision: **keep the writer, as a test-only crate.**  It MUST NOT be reachable
from the CLI, MUST NOT be published, and MUST NOT be a dependency of the
engine.  Its only job is to make the whole corpus a one-byte-comparison gate.

Caveat, and it is a real one: §9.2 holds only when §5.2 gave us TFM metrics.
A document that falls back to OpenType metrics cannot be byte-identical, and
the gate downgrades to "layout dump equal within 0.01 pt" for that document —
the run MUST say so, and the downgrade MUST be counted in the report.

### 9.3 Transcript gate

`trip.tex` compares the **log**, not only the DVI.  The transcript format is
therefore normative: `! ` error prefix, `l.NNN` context lines,
`<recently read>` / `<to be read again>` / `<argument>` frames,
`\errorcontextlines`, `\show`/`\showthe`/`\showbox` output, and the
`This is ...` banner shape.

## 10. Interfaces

### 10.1 CLI

    prelum [options] file[.tex]

    -o FILE              output path (default: file.svg / file.dvi)
    -T svg|dvi|xdv       output target (default: svg)
    --format pdftex|xetex   personality (default: pdftex)
    --interaction batch|nonstop|scroll|errorstop
    --jobname NAME
    --output-directory DIR
    --max-print-line N
    --no-cache / --cache DIR
    --font-dir DIR       where NAME.tfm and NAME.pfb live (repeatable)

Fonts are found by name: `NAME.tfm` for the metrics and `NAME.pfb` for the
shapes, searched in every `--font-dir`, then in `$PRELUM_FONTS` (a path list),
then next to the document, then in the working directory.  There is no font
map file yet; when there is one it decides which file a name means, and the
search order above still decides where that file is looked for.

Exit codes: 0 success, 1 typesetting errors, 2 usage, 3 I/O.

### 10.2 Library

    let mut eng = prelum::Engine::new(prelum::Config::default())?;
    let doc = eng.compile(source)?;          // -> Document
    for page in doc.pages() {                // -> &Page
        let scene = doc.scene(page);         // -> &Scene
        prelum_svg::write(scene, &mut out)?;
    }

`compile` MUST be pure with respect to the engine's caches: the same source
compiled twice MUST produce the same `Document` (§11.2).

### 10.3 Provider traits

`FileProvider` (TeX Live tree lookup), `FontProvider` (TFM and OpenType
loading, §5.2).  Both MUST be injectable, so a wasm build can serve fonts from a
content-addressed store instead of a filesystem.

## 11. Incrementality

11.1 **Normative**: the warm path MUST produce byte-identical SVG and
byte-identical DVI to the cold path.  A cache that can change output is a bug,
not an optimisation.

11.2 The evaluation model is **content-addressed memoisation**, in the
Typst/`comemo` sense: every layout function is pure, every input arrives as a
digest, and the dependency graph is *implied by the digests* rather than
maintained as an invalidation list.  A memoised function MUST NOT read mutable
engine state; a hidden read is a silent cache bug, so the signature is the
enforcement.

11.3 The delivery model is **diff and patch**, in the virtual-DOM sense:
`Scene::diff(old, new) -> Patch` over op identity, so a consumer (an editor, a
wasm host) applies a minimal edit instead of re-reading the page.  An empty
patch MUST imply byte-identical output.

11.4 Convergence (`\write`, `\label`, `\ref`, toc) is a fixed point over
document state, memoised like everything else.  When the fixed point does not
move, the extra pass MUST be skipped — not because "the aux file was cached",
but because the value did not change.

11.5 **Not memoised**: values that depend on evaluation *order* within a run
(`\count` at an arbitrary point, `\write` sequence, `\output` history).
These are recomputed every run; only layout is memoised.

11.6 The cache MUST be usable without a filesystem (wasm) and content-addressed
so it can be shared between processes.  The format file (§4.5) is a cache of
this kind, not a stable contract.

## 12. Citations

12.1 **No subprocess, no Perl.**  Prelum MUST NOT invoke `bibtex` or `biber`,
and MUST NOT implement their file formats:

- `.bst` is a postfix stack language — it is a small PostScript.  Writing an
  interpreter for it is the same mistake as the PostScript interpreter dropped
  in §13, and the styles are data, not code we want to ship.
- Biber is Perl plus XS modules plus an XML `.bcf` protocol.

12.2 Instead, citations are a **native engine over the input**: it reads the
`.bib` database (BibTeX syntax) or CSL-JSON and produces formatted entries
directly.  The model is `hayagriva` — the Rust citation engine Typst uses —
not BibTeX's architecture of "style program consumes a database".

12.3 The LaTeX protocol is still the contract.  `\cite`, `\nocite`,
`\bibliography`, `\bibliographystyle` and the `.aux` records
(`\citation`, `\bibdata`, `\bibstyle`, `\bibcite`) MUST behave as LaTeX
expects, so existing documents run unchanged.  The classic styles — `plain`,
`unsrt`, `alpha`, `abbrv`, `apalike`, `ieeetr`, `acm` — are implemented
natively.  An unknown `\bibliographystyle` MUST warn and fall back to
`plain`; it MUST NOT fail the run.

12.4 CSL (`.csl`) is the extension path, and the one modern documents use.

## 13. Non-goals

- PDF *for now*.  Deferred, not excluded (§14.6): the writer is additive over
  `Scene`, but it lands after the layout is right.
- The LuaTeX personality; the Lua interpreter; `\directlua`.
- The PostScript/EPS interpreter.  EPS is converted at build time.
- The BibTeX `.bst` interpreter and Perl Biber (§12).
- Type1 charstrings, PK bitmap fonts, METAFONT (§5.2).  Outlines are OpenType
  or TrueType, always.
- Being called TeX, or claiming compatibility with a specific TeX distribution's
  *bugs* beyond what §9 measures.

## 14. Open questions

1. **Virtual fonts.**  `vf` rewrites glyph lists and therefore affects layout,
   and a `vf` whose base fonts are Type1 has no OpenType source.  Decided: a
   driver that reads Type1 (the SVG target) follows the `vf` to its base font
   and draws that program's outline at the base code -- `ptmb8t` →
   `ptmb8r` → `utmb8a.pfb`, with the encoding the map names (`8r.enc`).  Still
   open: a packet that moves or scales the glyph inside its character (as
   opposed to a pure re-encoding), and embedding such a font as text rather
   than drawing it.
2. **`\special` semantics.**  Driver-specific by definition.  Proposal: a
   fixed set of recognised specials (`color`, `xcolor`, `hyperref`,
   `pgf`'s own) plus a recorded-and-ignored default.  Needs a decision before
   C2.
3. **`\write` streams and the auxiliary file.**  LaTeX's multi-pass
   convergence is observable in the transcript; §9.3 requires it, §11.3
   forbids caching it.  The cost of a full re-run per edit is the open risk to
   the incrementality claim.
4. **Metric fallback vs the byte gates.**  §5.2 allows OpenType metrics when a
   TFM is missing; §9.2's byte-identity cannot survive that.  Decide whether
   the gate is "byte-identical when TFM is present" (recommended) or whether
   the byte corpus must be TFM-complete by construction.
5. **`\pdfoutput` and `\pdftexversion`.**  Packages branch on these to decide
   whether they are in PDF mode.  Reporting `\pdfoutput=1` makes packages take
   the modern path (fewer DVI-only hacks) but invites `\pdf*` container work we
   ignore; reporting 0 makes them use DVI paths.  Must be decided before C2,
   because TikZ reads it.  Note that `-T dvi` does **not** imply
   `\pdfoutput=0`: the output target and the typesetting mode are separate, and
   conflating them is how DVI-only hacks get baked into a document.
6. **When PDF.**  The writer is straightforward once `Scene` is stable, but a
   PDF backend built early becomes the place where layout bugs hide, because
   PDF is what people look at.  Proposal: C3 first, then PDF, and PDF is never
   allowed to be the only way to see a bug.

## 15. Appendix: the `\pdf*` surface, classified

Measured over the 139 `\pdf*` primitives in `pdftex.web`: **81 S, 43 R, 15 A**.

### R — accepted, recorded, layout-neutral (43)

    pdfcompresslevel  pdfobjcompresslevel  pdfminorversion  pdfmajorversion
    pdfoptionpdfminorversion  pdfforcepagebox  pdfpagebox
    pdfoptionalwaysusepdfpagebox  pdfinclusioncopyfonts
    pdfinclusionerrorlevel  pdfoptionpdfinclusionerrorlevel
    pdfsuppresswarningpagegroup  pdfsuppresswarningdupdest
    pdfsuppresswarningdupmap  pdfomitinfodict  pdfinfoomitdate  pdfomitcharset
    pdfomitprocset  pdfuniqueresname  pdfcatalog  pdfinfo  pdfsuppressptexinfo
    pdftrailer  pdftrailerid  pdfpageattr  pdfpageresources  pdfpagesattr
    pdfgamma  pdfimagegamma  pdfimageapplygamma  pdfimagehicolor
    pdfimageresolution  pdfdecimaldigits  pdffontattr  pdfgentounicode
    pdfglyphtounicode  pdfnobuiltintounicode  pdftracingfonts  pdfdraftmode
    pdfobj  pdfrefobj  pdflastobj  pdfnames

These are the ones that mean "PDF exists and has a container".  SVG has no such
container, so recording them and doing nothing is *correct*, not a shortcut.
`\pdfobj`/`\pdfrefobj` (raw PDF objects) are recorded and ignored with a
warning: a package that builds raw PDF content cannot be honoured, but it must
still typeset.

### A — annotation, carries geometry into the scene (15)

    pdfannot  pdfstartlink  pdfendlink  pdflastannot  pdflastlink  pdfdest
    pdfoutline  pdfthread  pdfstartthread  pdfendthread  pdfdestmargin
    pdflinkmargin  pdfthreadmargin  pdfrunninglinkon  pdfrunninglinkoff

These map to SVG `<a>`, anchors and outline metadata; the geometry is real
even though the PDF container is not.

### S — semantic, and easy to mistake for R (the traps)

    pdfpagewidth  pdfpageheight  pdfhorigin  pdfvorigin     page geometry
    pdfsavepos  pdflastxpos  pdflastypos                    positions
    pdfximage  pdfrefximage  pdfximagebbox  pdflastxform     images
    pdfliteral  pdfsetmatrix  pdfsave  pdfrestore
    pdfcolorstack  pdfcolorstackinit                        graphics state
    pdffontexpand  pdfadjustspacing  pdfprotrudechars
    pdfprependkern  pdfappendkern  pdfnoligatures  pdfmovechars
    pdffakespace  pdfspacefont  pdfadjustinterwordglue      micro-typography
    pdfmapfile  pdfmapline  pdfpkmode  pdfpkresolution  pdfpxdimen
    pdftexversion  pdftexrevision  pdftexbanner  pdfoutput  pdfshellescape

The name says "PDF", the effect is on the box list.  `\pdfpagewidth` changes
the page box, `\pdfsavepos` is how TikZ finds absolute coordinates,
`\pdfximage` inserts a box, and the font-expansion family changes interword
spacing.  Getting this classification wrong is the difference between "TikZ
loads" and "TikZ does not".

(The remaining S primitives are the expansion-time helpers: `\pdfstrcmp`,
`\pdfmatch`, `\pdfmdfivesum`, the `\pdfescape*`/`\pdfunescapehex` family,
`\pdfprimitive`, the `\pdf*deviate` random generators, and the environment
queries `\pdffilesize`/`\pdffilemoddate`/`\pdfelapsedtime`.)
