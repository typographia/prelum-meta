# 13 — The PDF backend, and what it costs (M8)

M8 is deferred, and the roadmap says why: a PDF built before the layout is
right becomes the place where layout bugs hide, because PDF is what people
open.  This document does not argue with that.  It answers the question that
has to be answered before M8 is scheduled: **how much code is it, and what
does it break.**

Every number below is measured, by `wc -l` or `grep`, from this tree or from the
crates named.  Where a number is an estimate it says so and names the measured
thing it is anchored on.

---

## 1. The yardstick

`prelum-svg` is 1,429 lines and consumes exactly one input, `Scene`, with ten op
variants.  Its own breakdown, by function:

```
module header, Glyphs/Embeddable, Error        1-147   146
entry points, plan, font selection, document  147-339  192
page, groups, masks, PageBreak                339-477  138
`@font-face` and <defs>                       477-561   84
Image                                         561-594   33
op dispatch, Rect, Text                       594-684   90
glyph outlines (<symbol>/<use>)               684-769   85
Path, Clip                                    769-925  156
shadings, tiling patterns, mask paths         925-1132 207
path spelling, numbers                       1132-1282 150
helpers (bp, escape, base64)                 1282-1429 147
```

Each range runs from one function's start to the next, so the table accounts
for 1,428 of the file's 1,429 lines.  A PDF writer does the same walk with a
different syntax, and adds three things SVG does not need: an object layer, a
real font file, and cross-references.  That is the shape of the estimate in §7.

## 2. Scene to PDF, op by op

The Scene enum is `crates/prelum-scene/src/lib.rs:221-405`.  Ten variants:

| Op | what it carries | PDF |
|---|---|---|
| `Rect` | x, y, w, h, colour, optional `turn` matrix, opacity | `q` `cm` `re` `f` `Q`; an axis-aligned rule needs no `cm` |
| `Path` | start, segments (move/line/cubic/close), paint, colour, width, dash, join, cap, miter, opacity, shading, tiling, blend, mask | `m` `l` `c` `h`, `f` / `f*` / `S`, `w` `J` `j` `M` `d`, `g`/`rg`, `gs` for `ca`, `sh` or `SCN` with a pattern |
| `Text` | x, y, font, width, glyphs (+ advances), optional matrix, colour, opacity | `BT` `Tf` `Tm` `TJ` `ET`; `TJ` numbers pin the advances (§5.3) |
| `Clip` | start, closed segments, even-odd | `q` ... `W` (or `W*`) `n` |
| `Unclip` | — | `Q` |
| `Mask` | id, shapes in page space, inner ops, placement matrix | an `ExtGState` with `/SMask << /S /Luminosity /G <form> >>`, then `gs` |
| `Group` | opacity, matrix | a Form XObject with `/Group << /S /Transparency /CA` n `/ca` n `>>`, placed with `cm` `Do` |
| `EndGroup` | — | `Q` |
| `Image` | origin, u, v, bytes, mime | an Image XObject, `q` `cm` `Do` `Q` |
| `PageBreak` | width, height | `/Type /Page`, `/Contents`, `/MediaBox` |

Three conventions carry over from the SVG writer and must not be rediscovered:

1. **One page flip.**  Scene coordinates are y-down from the paper's top-left
   corner (`prelum-scene`'s doc comment).  PDF is y-up from the bottom-left.
   The writer emits one `cm` per page — `1 0 0 -1 0 H` — and nothing else
   flips, which is the same rule spec §8.6 states for SVG ("never as
   `scale(1,-1)` on a group").
2. **A scaled point is 1/65536 of a TeX point, and PDF's unit is the big
   point**: `value * 72 / 72.27 / 65536`.  The SVG writer's `bp()` does exactly
   this (`prelum-svg/src/lib.rs:1336`) and the PDF writer must call the same
   function, not a second copy of the constant.
3. **Order is meaning** (spec §6.3).  No deduplication of paths, and the
   content stream is one stream per page in scene order.

## 3. The object inventory

For a one-page document with one font, one image and one gradient:

| object | count | notes |
|---|---|---|
| `/Catalog` | 1 | `/Pages` |
| `/Pages` node | 1 | `/Kids`, `/Count` |
| `/Page` | per page | `/MediaBox`, `/Resources`, `/Contents`, `/Annots` |
| content stream | per page | 1, uncompressed or Flate |
| `/Font` simple | per Type 1 font | `/Subtype /Type1`, `/FirstChar`, `/LastChar`, `/Widths`, `/FontDescriptor`, `/Encoding` |
| `/FontDescriptor` + `/FontFile` | per font | `/Flags`, `/FontBBox`, `/ItalicAngle`, `/Ascent`, `/Descent`, `/CapHeight`, `/StemV` |
| `/Font` Type 0 + `/CIDFontType0` | per OpenType font | `/Identity-H`, `/CIDToGIDMap /Identity`, `/W` widths |
| Form XObject | per `Group`, per `Mask` | `/BBox`, `/Matrix`, `/Group`, `/Resources` |
| Image XObject | per `Image` | `/Width`, `/Height`, `/ColorSpace`, `/BitsPerComponent`, `/Filter` |
| `/ExtGState` | deduplicated | `/ca`, `/CA`, `/BM`, `/SMask` |
| `/Shading` + function | per `Shading` | `/ShadingType 2` or `3`, `/Function` for a multi-stop ramp |
| `/Pattern` (tiling) | per `Tiling` | `/PatternType 1`, `/PaintType 1`, `/XStep`, `/YStep`, `/PatternMatrix` |
| `/Annot` | per link | `/Subtype /Link`, `/Rect`, `/Border`, `/A` or `/Dest` |
| `/Info`, `/ID` | 1 each | `/Producer`, and `/ID` which must be deterministic (§8.2) |
| xref table + trailer | 1 | classic table, not a cross-reference stream |

`prelum-scene` has **no annotation op**: `Anchor`, `Annotation` and `Link` are
named in spec §6.3 rule 4 and do not exist in `Op` (`grep -c` over the enum
finds `PageBreak`, not `Annotation`).  Links are one of M8's four stated
deliverables, so M8 must add the op first, and both writers get it (§9, §13).

## 4. Fonts

### 4.1 Type 1 (the `pdftex` personality)

The layout's advances came from the TFM, so the PDF's `/Widths` must be the
TFM's, scaled to 1/1000 text space.  `prelum-type1` already parses the program,
and `glyph_name(code)` plus `encoding()` give the `/Encoding` differences.

Two ways to embed, and the cheap one is first:

- **whole program** (~80 lines): `/FontFile` = the .pfb bytes, `/Encoding` =
  `/.notdef` slot plus a `Differences` array of the names the page uses.
  `cmr10.pfb` is **26,882 bytes**, so a document costs that much per font
  before Flate.  This is legal, it is what a "do not subset" switch does, and
  it is enough to make the writer correct.
- **subset** (~400 lines): rebuild the cleartext header, keep only the used
  `CharStrings`, re-encrypt the private dictionary (`eexec`, `lenIV`=4, each
  charstring encrypted again) and rewrite `/Encoding`.  `prelum-type1`
  decrypts both sections now (`parse.rs`), so the inverse is a known
  transformation, not a new format.

`pdftex` itself subsets and takes `/Widths` from the TFM; we do not pretend
to match its bytes, only its page: the pixel tolerance in `docs/02` §2.

### 4.2 OpenType (the `xetex` personality)

A glyph id above 255 is not addressable in a simple font, so this is
`/Type0` with `/Identity-H`: two-byte codes that *are* the glyph ids, which is
also what XDV writes (§7.2 of `docs/12`).  The embedded program is
`/FontFile3` with `/Subtype /OpenType` (or `/CIDFontType0C` for bare CFF).
Subsetting is the hard part and it is M8c, not M8a.

`OS/2.fsType` applies exactly as it does for the SVG subset
(`prelum-woff2::allows`, spec §8.2): a restricted font is never embedded;
draw it as outlines instead, once, with a warning.

### 4.3 What the writer needs from the engine

`/Widths` are metrics, and metrics live behind `Metrics` (`docs/12` §4).  So
`prelum-pdf` depends on `prelum-font`, not on `prelum-font-tfm`: the writer asks
the same object the layout asked.  If they can disagree, they will.

## 5. Content details that decide whether it matches

### 5.1 Colour

`Colour` is `Gray(u8)` or `Rgb(u8, u8, u8)` — two variants, both 8-bit
(`prelum-scene`:198).  PDF could carry `DeviceCMYK` in four numbers, but the
scene has already collapsed CMYK through a 250,563-byte table
(`crates/micro-gs/data/cmyk-rgb.bin`, `cmyk()` at `micro-gs/src/lib.rs:3888`).
So a PDF of a CMYK picture is 8-bit RGB and will differ from `pdflatex`'s
`DeviceCMYK` by the table's error.  That is a scene limitation, not a writer
bug; fixing it means a `Colour::Cmyk` variant and a change at the
`micro-gs` boundary, which is a separate decision (§13).

### 5.2 Dash, cap, join, miter

`Path` carries `dash: Vec<Scaled>`, `join: u8` and `cap: u8`.  The scene's
numbers *are* PDF's: cap `J` 0 butt, 1 round, 2 projecting; join `j` 0 mitre,
1 round, 2 bevel.  SVG's attribute values differ in spelling (`square` for
projecting) but not in order, so there is nothing to invert — the only real
risk is `miter: f64`, which is a number in line widths, and both PDF and
PostScript default it to 10.  One unit test per value anyway.

### 5.3 Text, and why `TJ`

A `Text` op is one font, one baseline, a run of glyphs with advances, and an
optional matrix.  The naive encoding is `Tf ... Tm (string) Tj`.  It is wrong
whenever the font's own advance for a glyph differs from the advance the
layout used.  The two are rounded differently — TFM stores design-size/2^20,
Type 1 and OpenType store 1/1000 em — so they can differ in the last place
(spec §5.2 measures 0.00045 em between `cmr10.tfm` and `lmroman10-regular.otf`).

So: `TJ` with one adjustment per glyph, `(our_advance - font_width)` in
1/1000 em.  Positions are then pinned to the scene whether or not `/Widths` is
right, `/Widths` stays correct for text extraction and selection, and the
mechanism is the same one the DVI writer uses when it chooses `right3` over
`w1` (it does not trust the reader to have the same metrics).  This is ~20
lines and it removes an entire class of "the PDF is a unit off" failure.

The run's optional `matrix` is a `Tm`; it is the picture's transformation, and
it must be composed with the page flip, not replace it.

### 5.4 Transparency

Three different things, three different PDF features:

- `Path.opacity` and `Text.opacity` → `/ca` (fill) and `/CA` (stroke) in an
  `ExtGState`, deduplicated by value.  This is a constant alpha, PDF 1.4.
- `Group` → a Form XObject whose `/Group` is `/S /Transparency` with `/CA` and
  `/ca`.  That is what makes overlapping strokes inside the group composite
  once instead of darkening where they cross — the exact reason pgf wraps a
  transparency group in a form.
- `Mask` → a soft mask: an `ExtGState` with `/SMask << /S /Luminosity /G`
  form `>>`.  `Mask.shapes` are already page-space paths and `Mask.matrix` is
  already "as SVG writes one" (`prelum-scene`:350), so the form's `/Matrix`
  is that matrix and the `/BBox` is the shapes' box in the *form's* space.  The
  two-space trap the roadmap records for fadings lives here: a mask whose
  shapes are in one space and whose `BBox` is in another clips its own ramp
  (see the roadmap's "A mask carries what the box drew").

`Path.blend` is a named mode (`Option<String>`, from `.setblendmode`) and maps
to `/BM`.  PostScript's names are PDF's names for the standard modes, so the
mapping is a lookup; a name with no PDF equivalent is reported once and dropped.

## 6. What is genuinely hard

In order of risk, with what makes each hard:

1. **Tiling patterns.**  The roadmap already records the seam: PostScript's
   `makepattern` maps pattern space to the *current user space* (the picture);
   PDF's `/PatternMatrix` maps it to the *default coordinate system of the
   page*.  Measured on `tikz-transparency/017`: our cell boundaries at
   `y = 0.06 + 11.339k`, pdflatex's at `y = 10.30 + 11.339k`.  `Tiling.matrix`
   is documented as "pattern space -> page, as SVG writes `patternTransform`"
   — i.e. already page-anchored — so the PDF writer must *not* re-anchor it,
   and the SVG and PDF outputs will agree with each other and differ from
   `pdflatex` on the same block.  That is the seam, and the gate's answer is
   the one it already gives: two references disagree, so the block is judged on
   what it has.
2. **Soft masks and their `BBox`.**  §5.4.  A form's `/BBox` is the shapes'
   box in the form's own space; getting it there from page space is one
   inverse.
3. **Transparency groups that nest.**  `Group`/`EndGroup` nest, and a nested
   group inside a soft mask's form is legal but needs its own resources.  The
   scene guarantees balance (the roadmap's "A page keeps its groups balanced"),
   which is half the problem.
4. **Font subsetting.**  §4.1.  Type 1 subsetting is a re-encryption, not a new
   format, but every byte has to be right or the font is rejected by the
   viewer, and a viewer that rejects a font draws nothing.
5. **Two-pass object numbering.**  A page's `/Resources` must name fonts and
   XObjects whose object numbers are not known until they are written.  Either
   two passes (collect, then write) or a forward-reference table; two passes is
   simpler and is what makes `/Length` and xref offsets exact.
6. **Determinism.**  Spec §8.5: no timestamps, no random ids.  `/Info`'s
   `/Producer` is a constant; `/ID` is derived from the content digest (the
   repo already has content addressing) or omitted.  A writer that uses a
   random `/ID` fails the scene-digest milestone (I3) for no benefit.

## 7. The estimate

Module by module, in lines, with the SVG function it corresponds to:

| module | with lopdf | hand-rolled | anchor |
|---|---|---|---|
| `lib.rs`: entry, pages, resources, assembly | 350 | 350 | `write_document`/`write_page`, 138 |
| `content.rs`: ops to operators, colour, dash, caps | 650 | 650 | `write_text_op`/`write_path`, 90 + 156 |
| `text.rs`: `BT`/`Tm`/`TJ`, run splitting, `/Widths` | 250 | 250 | the `Text` arm of `write_text_op` |
| `xobject.rs`: forms for `Group`/`Mask`/`Image` | 400 | 400 | mask/tiling/defs, 291 |
| `gstate.rs`: `ExtGState` cache | 200 | 200 | new |
| `shading.rs`: `sh`, type 2/3, functions | 350 | 350 | `gradient`, 78 |
| `pattern.rs`: type 1 tiling | 300 | 300 | `tiling_element`, 42 |
| `font_type1.rs`: descriptors, widths, encoding | 450 | 450 | new |
| `subset_type1.rs` | 400 | 400 | `prelum-woff2`'s CFF subset, 242 |
| `image.rs`: XObject, colour space, filter | 180 | 180 | `write_image`, 33 |
| `annot.rs`: link annotations (needs the Scene op) | 250 | 250 | new |
| object layer: `Object`, dictionary, string encoding | — | 700 | `prelum-woff2/src/sfnt.rs`, 437 |
| xref table, trailer, `/ID`, two-pass offsets | — | 200 | `prelum-dvi`'s postamble, in 1,520 |
| streams: `/Length`, optional Flate | — | 150 | `woff2.rs`, 92 |
| **total** | **≈ 3,780** | **≈ 4,830** | |

Plus tests, in the proportion this repo keeps: `prelum-svg` is 1,429 lines with
705 lines of tests, so ~45 %.  Call it 1,700 and 2,200 more.

Three cross-checks on those numbers:

- `prelum-svg` does the same ten ops, shadings, tiling, masks, groups and text
  in 1,429 lines.  The PDF content layer is 650 + 250 + 400 + 200 = 1,500 — the
  same order, slightly larger, because PDF needs an `ExtGState`, a `BBox` and
  a resource dictionary per object where SVG needs an attribute.
- `prelum-woff2` builds an OpenType font from Type 1 charstrings, compressed, in
  970 lines.  A Type 1 subset is a smaller transformation of the same data;
  400 lines is the honest order.
- The vendored `lopdf` 0.45.0 is 46 files and 31,088 lines, of which the parts a
  writer uses are `object.rs` 2,456, `writer.rs` 873, `xref.rs` 482,
  `document.rs` 1,361 and `creator.rs` 517 = **5,689**.  So the object layer
  costs 1,050 lines here and 5,689 there; the difference is that lopdf is also
  a reader, an editor, and handles encryption, object streams and every
  compression filter.

## 8. lopdf, or the object layer we write

**Recommendation: write the object layer; keep lopdf as a test oracle, never a
dependency of the writer.**

Reasons, in order:

1. **We only write.**  Two thirds of lopdf is reader, editor and encryption
   (`reader.rs` 4,340, `parser/` 3,002 + 1,161, `encryption` 1,306 + 1,414).
   None of it is used by a serialiser.
2. **Determinism is a requirement, not a preference** (spec §8.5, milestone
   I3).  lopdf's `/ID` comes from `rand`/`getrandom`; we would override it and
   still carry the dependency.
3. **A3's constraints.**  lopdf's default features are `chrono-clock` and
   `rayon` (`Cargo.toml`: `default = ["chrono-clock", "rayon"]`), i.e. threads,
   which wasm never enables.  It can be built `default-features = false` with
   `wasm_js` for `getrandom`, and then it still pulls `encoding_rs`,
   `indexmap`, `flate2`, `zlib-rs`, `memchr` and `getrandom` — a dependency
   tree for code we do not need.
4. **The house style already does this.**  `prelum-dvi` writes a binary format
   byte-exactly in 1,520 lines; `prelum-woff2` writes sfnt tables in 437.  A
   PDF object layer is 1,050 lines of the same kind of code, and being
   deterministic is easier when you own the bytes.
5. **The oracle is already there.**  The pixel gate renders through
   `torcular`, which parses with a forked `hayro` (torcular `Cargo.toml`
   patches `hayro-syntax`, `hayro-interpret`, `hayro-jbig2`, `hayro-jpeg2000`
   by path).  A PDF that torcular draws is a PDF whose objects, xref and
   streams are right — a stronger check than lopdf's agreement with itself.  Add
   lopdf as a **dev-dependency by path** (`/home/nzinfo/src.pdfium/torcular/vendor/lopdf`)
   for a structural test that every object number resolves, in the spirit of
   docs/08 E6.

What we lose: lopdf's Flate writer.  PDF permits uncompressed streams, so v1
writes `/Length` only and adds compression later with `miniz_oxide` (pure Rust,
in the local cache) behind the same interface.  A page of vector art is a few
tens of KB uncompressed; that is acceptable for M8a and it keeps the first
correct PDF small.

## 9. Additivity, the crate, and the feature

`Scene` is device-neutral; nothing in this document adds a field the SVG writer
has to know about, except the annotation op in §3, which is additive by
construction (a writer that does not know it ignores it, and the SVG writer
would gain a clickable link as a side effect).

- **Crate:** `prelum-pdf`, L7 in `prelum/migration/RULEBOOK.md`'s table, which
  already names it: `| L7 PDF | prelum-pdf | M8 |`.
- **Entry point:** `prelum_pdf::write(scene: &Scene, fonts: &dyn Fonts, out:
  &mut dyn Write) -> Result<Report, Error>`.  `Fonts` is the two traits the SVG
  writer already has (`Glyphs` and `Embeddable`, `prelum-svg/src/lib.rs:24-55`)
  plus `width(font, code) -> Scaled`, moved to `prelum-font` and re-exported by
  `prelum-svg` so there is one contract for "a writer's access to a font".
  `Report` carries the warnings the CLI prints: a restricted font, an
  unsupported blend mode, an `/ID` that was omitted.
- **Feature:** a cargo feature `pdf` on `prelum-cli`, off by default, that pulls
  `prelum-pdf` and enables `-T pdf`.  Off by default because M8 is not in the
  acceptance path yet and the wasm bundle should not carry a writer nothing
  calls; a `-T pdf` on a build without it is "this build has no PDF target",
  which is an honest failure.
- **No new dependency in the default build.**  `prelum-pdf`'s only dependency
  is `prelum-font` (and `miniz_oxide` later, behind the same feature).

## 10. The gate

The acceptance path exists and needs no new tooling:

`tools/svg-pixels.py` has `render_pdf(pdf, out, dpi, drawer)` (:126) with three
readers — `poppler`, `mupdf` and `torcular` — and `TORCULAR` is resolved from
the environment or `/home/nzinfo/src.pdfium/torcular/target/release/torcular`
(:320-327).  So the M8 gate is:

```
prelum -T pdf doc.tex          -> ours.pdf
prelum doc.tex                 -> ours.svg
render_pdf(ours.pdf, a.png, 300, "torcular")
resvg(ours.svg, b.png, 300)
compare(a, b) within docs/02's 0.05 %
```

Two independent implementations on two sides of our own IR: the PDF side is
`torcular` → `hayro`, the SVG side is `resvg`.  A divergence localises to the
writer, because the scene is the same object.

This gate is *rasterisation equality*, not byte equality — pdftex's own PDF
cannot be reproduced byte for byte (object numbering, `/ID`, compression) and
docs/08 D1 already says so.

## 11. Staged milestones

M8 as one milestone is too big to judge.  Split it:

| stage | content | exit check |
|---|---|---|
| **M8a. geometry** | object layer, page tree, content streams, `Rect`/`Path`/`Clip`/`Image`, shadings, tiling patterns, text as **outlines** (reusing `Glyphs`), `PageBreak` | every chapter that uses no transparency and no text passes the pixel gate through the PDF as it does through the SVG; a two-page document has both pages |
| **M8b. fonts and transparency** | Type 1 whole-program embedding, `/Widths` from `Metrics`, `TJ` pinning, `ExtGState`, `Group`, `Mask`, `Shading`, `Tiling`, `blend` | text chapters at 0.05 % with real fonts instead of outlines; the fading blocks (`tikz-transparency/019-027`) at their current numbers; text extraction returns the document's string |
| **M8c. the rest** | Type 1 subsetting, `/Type0` + `/Identity-H` for OpenType, link annotations (with the new Scene op), optional Flate | a subset PDF is within 10 % of pdflatex's file size for the same one-page document and passes the same gate; a link is clickable in poppler and mupdf |

M8a is the important split.  It makes the object layer, the page tree and the
coordinate convention testable before a single font byte is written, and it is
about 3,000 lines: 1,050 object layer, 350 entry and pages, 650 content, 100
text-as-outlines, 180 images, 350 shadings, 300 tiling.  Every failure in it is
geometry, which is the kind of failure the pixel gate localises well.

## 12. Risks, with the measurement that makes each one real

| risk | evidence |
|---|---|
| the tiling seam gives two different PDFs | roadmap, `tikz-transparency/017`: ours `0.06 + 11.339k`, pdflatex `10.30 + 11.339k` |
| CMYK is already RGB | `Colour` has two variants; `cmyk-rgb.bin` is 250,563 bytes; `cmyk()` at `micro-gs/src/lib.rs:3888` |
| a mask's `BBox` in the wrong space clips its ramp | `Mask.matrix` is "as SVG writes one" (:350), `Mask.shapes` are page-space |
| links cannot be written at all | no `Annotation` op in `Op` (`lib.rs:221-405`) |
| precision: SVG's 6 decimals is a display choice, not a bound | spec §8.6 fixes 6 decimals for SVG; PDF's number syntax is free-form, so the writer prints full precision and must not inherit the SVG formatter |
| font subset bugs fail silently | a rejected `/FontFile` draws nothing; `cmr10.pfb` is 26,882 bytes, so M8b's whole-program path has no subset to get wrong |
| object numbering at scale | `lopdf`'s object model, writer, xref, document and creator are 5,689 lines for the same job |

## 13. What this document does not decide

- Whether `Colour` gains `Cmyk` (§5.1).  It is a scene change, and the scene is
  shared with SVG, so it is a decision for a document that changes both
  writers.
- Whether the annotation op is `Op::Link { rect, target }` or the more general
  `Op::Annot { subtype, rect, dict }`.  The first is testable; the second is a
  dictionary escape hatch.  Proposal: the first, and a `Dict` variant only when
  a real document needs it.
- Whether PDF is ever the *default* target.  It should not be: SVG is the
  product path (spec §8.1), and PDF exists because people print.
