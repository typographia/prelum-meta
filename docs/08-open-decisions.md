# 08 — Open decisions

Everything still undecided, in one place, so it does not live in a
conversation.  Each entry says what it blocks and what I would do.

## Decided 2026-11-01

| Id | Decision |
|---|---|
| A1 | **Two error modes.** `--strict` (CLI default, the only mode the byte gates run in) reproduces TeX exactly, including abandoning the paragraph. `--continue` (library default, the editor) never abandons, emits error nodes, and does not claim a TeX-identical transcript. |
| A2 | **Four crates to start** — `prelum-input`, `prelum-core` (expand + box + math + align), `prelum-scene`, `prelum-cli`. Split only when a crate earns it. |
| A3 | **Reuse existing crates for parsing**, write our own for layout. `skrifa`/`read-fonts` (OpenType), `rustybuzz` (shaping), `hayagriva` (citations). Hard requirement: every dependency builds for `wasm32-unknown-unknown` with no C toolchain and no threads. **Pinned 2026-11-26:** `skrifa` 0.45.1 with `read-fonts` 0.42.1 — measured to build offline for the host and for `wasm32-unknown-unknown` (10 packages, ~12 s each). `rustybuzz` is **not** in the local cargo cache and there is no coreseekdev fork of it or of `skrifa`, so M7 phase 2 needs the network or a vendored copy; phases 0, 1 and 3 do not. Where a PDF or PDF-reading dependency is needed, prefer the coreseekdev forks: `lopdf` (object layer), `hayro` (reader), `tiny-skia` (rasteriser). |
| A4 | **The format file is a cache, not a contract.** Serialise our own state; never interchangeable with a TeX `.fmt` (those are memory images of `mem[]`/`eqtb`, which we do not have). A `--format=prelude` mode stores token lists instead, for debugging. See E6 for the interop we *do* want. |
| A5 | **Hyphenation via `FileProvider`**, with a content-addressed bundle of common languages in the wasm build. |
| B3 | **DVI emits the same driver specials `pdftex` emits** (`color`, `pdfcolorstack`, links, images), so `prelum -T dvi \| dvipdfmx` behaves as it would after `pdftex`. A silent drop of colour is a bug, not a limitation. |
| C2 | **Incrementality is content-addressed memoisation (Typst/`comemo`) plus scene diff and patch (virtual DOM).** The dependency graph is implied by digests, not maintained by hand; the consumer applies a minimal patch instead of re-reading the page. Details in `docs/01-architecture.md` and spec §11. |
| E1 | **Text by default, outlines optional** (`--outlines`). Text mode emits `<text>` + `@font-face` with an embedded woff2 subset — never SVG 1.1 `<font>`. Embedding respects `OS/2.fsType`; a restricted font falls back to outlines. Both modes are gated, against the matching `dvisvgm` mode. |
| E2 | **Glyph dedup on, scope follows output scope**: per page for one-file-per-page, document-wide for `--single-file`. |
| E3 | **One file per page** by default; `--single-file` emits nested `<svg>`. |
| E4 | **Follow dvisvgm's conventions where they are format, depart where they are product**: pt, 6 decimals, y-down with baseline-anchored text, page box by default (`--bbox=min` to match dvisvgm's tight box). Measured from dvisvgm 3.6, not guessed. |
| E5 | **Single-threaded core**; `rayon` behind a feature, over independent paragraphs only; wasm never enables it. |
| E6 | **A `.fmt` reader as a test oracle** — never shipped, never a dependency. |

## Decided 2026-11-26

| Id | Decision |
|---|---|
| F1 | **A personality is three values resolved once**, `CharModel` / `FontBackend` / `PrimitiveSet`, selected before the format loads and recorded in its header. No per-primitive `dyn` (spec 7.2); the primitive registry stays one dense table with a personality mask per entry. |
| F2 | **Metrics are a trait in a new `prelum-font` crate**, implemented by `Tfm` and by the OpenType reader, with an enum `FontMetrics` in the eqtb because the save stack needs `Clone` and `Font` needs `PartialEq`. `prelum-math` sees `&dyn Metrics` and never OpenType; the MATH table reaches it as `\fontdimen 10..` (xetex.web:16792). |
| F3 | **A shaped run is a new `Node::Word`**, not a widened `Ligature.components`. The box list keeps the characters (for `\showbox` and hyphenation) and the glyph array (for the writers); four files walk nodes, not ten. |
| F4 | **The `xetex` personality does not have `\pdfoutput`** — `grep -c pdfoutput xetex.web` is 0 over 34,428 lines. Undefined, not 0, so `\ifdefined\pdfoutput` is false and a package takes its XeTeX branch. |
| F5 | **`xetex` emits XDV and refuses `-T dvi`.** A native font cannot be written as `fnt_def` + `set1`; a `-T dvi` request under that personality is a diagnostic, not a file `xdvipdfmx` will misread. Implemented 2026-11-28 (`c15fa2a`), and the DVI writer's own 8-bit limits went with it: a font number above 255 used to wrap, and `set1` could not carry a 16-bit glyph id. |
| G1 | **The PDF object layer is written here** (~1,050 lines): `lopdf`'s writer parts are 5,689 lines and two thirds of the crate is a reader, its default features are `chrono` + `rayon`, and spec §8.5 needs a deterministic `/ID`. `lopdf` stays a **dev-dependency oracle** (E6's spirit). |
| G2 | **`prelum-pdf` is L7 with an entry point `prelum_pdf::write(scene, &dyn Fonts, out)`**, behind a `pdf` feature on `prelum-cli`, off by default. Additive because `Scene` is device-neutral; `-T pdf` on a build without it says so. |
| G3 | **PDF is judged by rasterisation equality**: our PDF through torcular (`tools/svg-pixels.py:126`, `:320`), our SVG through resvg. Never byte equality. Staged M8a (geometry), M8b (fonts, transparency), M8c (subsetting, Type 0, annotations, Flate). |

## Decided 2026-11-27

| Id | Decision |
|---|---|
| F11 | **The catcode table is 256 entries plus a sparse map above 255** (settles F7).  `CatcodeTable` keeps `codes: [Catcode; 256]` and adds `BTreeMap<u32, Catcode>`; a code whose category is `Other` (the default) is not stored, so a pdftex run and every document that never writes a wide code pay one index and a predictable bound check, not a probe.  The map is **part of the format**: the catcode section writes the 256 bytes, then a `u32` count and sorted `(u32 code, u8 cat)` pairs, and `CatcodeTable::digest` covers both halves.  A dense `[Catcode; 0x110000]` was rejected at 1.1 MB per table and a `HashMap` at one hash per wide character, when the only writer is `\catcode` on a scalar. |
| F12 | **A character token carries `char`.**  `Token::Char(u8, Catcode)` was the third place the 8-bit assumption lived, beside the buffer and the catcode table; phase 0 made it `Token::Char(char, Catcode)`, and the meanings (`\chardef`, `\let\x=é`), the format encoding and the transcript printers widened with it.  `\char` and `\catcode` scan up to `biggest_usv` under `xetex` (`char_code`), 255 under `pdftex`.  Tables that are still TeX's 256 entries — `\lccode`, `\uccode`, `\mathcode`, the TFM character codes — narrow at the boundary and leave a code above them unchanged, which is phase 3's `\Umathcode`/`\Udelcode` work. |  **Revised 2026-11-28:** the code tables themselves went wide.  `\lccode`, `\uccode` and `\sfcode` keep a sparse `BTreeMap` above 255 under `xetex` (the F11 shape), because expl3's catcode tables assign them over every Unicode scalar and LaTeX will not load without it; the 256-entry arrays stay as the pdftex table and the fast path, and hyphenation still reads only those. |

## Decided 2026-11-28

| Id | Decision |
|---|---|
| F13 | **The `Metrics` trait is wider than section 4.1 sketched, and the cmap is not on it.**  Phase 1 found that `prelum-math` really asks a font for `char_info`, `lig_kern`, `extensible`, `kern` and `param`, so all five are on the trait; the OpenType arm answers the ligature and extensible questions with none, which is the truth before a shaper exists.  Scalar-to-glyph-id stays off the trait (`OtfFont::glyph`): a TFM code is an encoding slot and has no such question, and putting it on the trait would force the TFM implementation to lie. |
| F14 | **A glyph id travels as `PlacedGlyph::code`, with `CodeSpace` saying how to read it.**  `Scene` gains `CodeSpace::{Tex, GlyphId}` per font (a parallel array, so `Scene::Font` is unchanged and older callers still compile).  A text-mode writer refuses a `GlyphId` font with `NoUnicode` rather than reverse-mapping the cmap, because there is no string to write until shaping exists.  The alternative -- a second glyph node type -- would have made every node walker care. |

## Blocks M4 / C1

### B1. The `\special` whitelist (spec §14.2)

Which specials are interpreted rather than recorded?  Proposal: `color`/
`xcolor`, `hyperref`, `pgf`'s own, `dvips` page specials; everything else
recorded and ignored with a warning.  Must be pinned before C2, because TikZ
emits pgf-specific specials.

### B2. `\pdfoutput` and `\pdftexversion` (spec §14.5)

TikZ branches on them.  **Settled.**  `\pdftexversion` is pdfTeX 1.40.28
(`spec/engine.allium`), because that is what the acceptance oracle,
`pdflatex -output-format=dvi`, reports, and the claim is about behaviour.
`\pdfoutput` is **0**, the oracle's value, kept in one place the way the
version is (`expand::PDFOUTPUT`) and reachable as an ordinary integer
parameter, so a group restores it and `\pdfoutput=1` still works.  The
proposal of 1 would have made a `-T dvi` build disagree with the thing it is
measured against; it becomes 1 when `-T xdv` exists, since that is the target
where 1 is true.

Under the `xetex` personality the question does not arise: `xetex.web` (34,428
lines) contains `pdfoutput` zero times, so the primitive is **undefined** there
and `\ifdefined\pdfoutput` is false.  XeTeX does define six `pdf`-named
primitives — `\pdfpagewidth`, `\pdfpageheight`, `\pdfsavepos`, `\pdflastxpos`,
`\pdflastypos`, `\XeTeXpdffile` — and the first two are real dimensions that
set the page.

### B4. Virtual fonts (spec §14.1)

`vf` rewrites glyph lists and affects layout.  With OTF-only outlines, a `vf`
whose terminals are Type1 has no vector source.  Proposal: support `vf` only
when every terminal font resolves to OpenType; warn otherwise.

## Blocks C2

### C1. Metric fallback vs the byte gates (spec §14.4)

Byte identity needs TFM metrics; a missing TFM falls back to OTF metrics and
breaks it.  Proposal: the byte corpus must be TFM-complete by construction, and
any fallback inside a gate run is a **failure**, not a downgrade.

### C3. `-T xdv` for the `xetex` personality

XDV is DVI plus XeTeX's own specials.  **Settled (2026-11-26):** the `xetex`
personality always emits XDV — it is what `xdvipdfmx` expects, and pretending
otherwise creates a format nobody consumes.  The stronger reason is that a
native font has no DVI encoding at all: glyphs are 16-bit ids written by
`set_glyphs` (253) against a font defined by `define_native_font` (252), and
`prelum-dvi` writes `ch & 0xff` after a single `SET1`.  A `-T dvi` request
under that personality is therefore refused with a diagnostic.

## Blocks M7

The five decisions above are F1-F5.  What is left:

### F6. The `\XeTeX*` surface
65 `\XeTeX*` names and 13 `\U*` (measured from `xetex.web`).  Implementing all
of them is not M7 — most are page or font metadata nothing in T3 reads.
Proposal: implement the ones a package tests with `\ifdefined`, let the rest
exist and report "not supported" when called, so a test and a failure are both
honest.  Decide when the first `fontspec` document is in the gate.

**Settled 2026-11-28 (phase 3).**  All 65 are bound under `xetex`: fourteen
are stored settings, `\XeTeXcharglyph` and `\XeTeXfonttype` answer from the
font, the rest of the last_items and converts answer zero after scanning their
arguments, and six extension commands stop with `Unsupported`.

### F7. Catcodes above 255
**Settled 2026-11-27 as F11.**  TeX82's table is `[Catcode; 256]`; XeTeX
indexes by the character, up to `biggest_usv` (`def_code`,
xetex.web:27993).

### F8. `\the\font` for a native font
XeTeX prints the name in quotes, then ` at ` and the size, switching the quote
character if the name contains one (xetex.web:28415-28430).  Cheap to match;
decide when an OTF document's transcript is first compared.

### F9. `\fontdimen` writes on a native font
XeTeX allows writing the eight synthesised values and grows the parameter list
for the last font (`find_font_dimen`, xetex.web:13483).  Nothing in
`fontspec` does it; implement when a document needs it.

### F10. Format portability
A format built under one personality is refused under the other.  The
alternative, one format for both, makes every primitive index
personality-relative.  Proposal: refuse, and say which personality built it.

## Blocks M8

The three decisions above are G1-G3.

### G4. The annotation op
`Op` has no annotation variant, so links cannot be written by any writer.
Proposal: `Op::Link { rect, target }` first — testable, and the SVG writer
gains a `<a>` for free — with a dictionary escape hatch only when a real
document needs one.

### G5. `Colour::Cmyk`
The scene holds `Gray(u8)` and `Rgb(u8,u8,u8)`; CMYK is collapsed through a
250,563-byte table in `micro-gs`.  PDF could carry `DeviceCMYK` exactly.  This
is a scene change shared with SVG, so it is a decision for both writers, not a
PDF detail.

### G6. Compression
PDF permits uncompressed streams, so v1 writes `/Length` only.  When size
matters, `miniz_oxide` (pure Rust, in the local cache) behind the same
interface.  Decide after M8b, with the file sizes measured against pdflatex's.

## Later

### D1. PDF (spec §14.6)

After C3, additive over `Scene`.  The gate is rasterisation equality, not byte
equality — pdftex's PDF cannot be reproduced byte-for-byte (timestamps, object
numbering).

**Designed 2026-11-26 (`docs/13-pdf-backend-size.md`):** ≈ 3,780 lines with
`lopdf` as the object layer, ≈ 4,830 with the object layer written here; the
second is recommended (G1).  The gate is already implemented: our PDF through
torcular, our SVG through resvg, the same 0.05 % tolerance.  Staged M8a
(geometry, text as outlines, ≈ 3,000 lines), M8b (fonts, transparency), M8c
(subsetting, Type 0, annotations, Flate), because a single M8 is too big to
judge.

### D2. wasm asset delivery

The LibrePaper model (content-addressed, working-set-per-engine) is the
reference.  Undecided: whether Prelum ships its own bundle format or reuses
theirs.  Not blocking until W1.

### D3. Versioning

Does a Prelum release claim a TeX Live year ("implements TL2025 semantics")?
Proposal: yes — the semantics have a version, and the spec already names one.
