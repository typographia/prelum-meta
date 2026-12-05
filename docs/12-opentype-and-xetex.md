# 12 — OpenType and the XeTeX personality (M7)

M7 adds a second personality to the same core: UTF-8/UTF-16 input, OpenType
fonts for both metrics and outlines, Unicode shaping, and the two LaTeX
packages that need them (`fontspec`, `unicode-math`).  This document names every
place the two personalities differ, the crate boundary for each, and the order
to build them.

Exit is the roadmap's: T3 passes under `xetex`, and the same corpus still
passes under `pdftex`.  That second half is not a formality.  It is the test
that the new metrics path did not leak into the old one.

---

## 1. What exists, measured

```
prelum-input        1389   bytes, lines, catcodes (256-entry table)
prelum-font-tfm     1503   TFM: metrics, lig/kern, extensibles, params
prelum-font-otf     2596   sfnt, cmap (formats 4, 12), hmtx, glyf, CFF, Type 2
prelum-type1        1540   Type 1: charstrings as outlines, encodings
prelum-woff2         970   Type 1 -> OpenType/CFF subset -> WOFF2
prelum-box          1563   node list; Glyph.ch is u32, Ligature.ch is u32
prelum-par          1009   line breaking, hyphenation
prelum-math         5944   mlist -> nodes; reads metrics through MathFonts
prelum-scene        1934   box list -> flat op list
prelum-svg          1429   scene -> SVG
prelum-dvi          1520   page list -> DVI, and a reader
prelum-expand      18118   L1: eqtb, expansion, box building, page
prelum-cli          1119   driver: font files, map, encoding, targets
micro-gs            4462   the PostScript subset a picture's program runs in
```

Four things are already what M7 needs, and each is load-bearing:

1. **A character is `char`/`u32` above the tokenizer.**  `Glyph.ch`,
   `Ligature.ch`, `PlacedGlyph.code` and `Node::Glyph` are all 32-bit.  The
   8-bit assumption lived in three places: `CatcodeTable`'s
   `codes: [Catcode; 256]` (`prelum-input/src/catcode.rs`), the tokenizer's
   buffer (`buf: Vec<u8>`, `lexer.rs`) and the token itself
   (`Token::Char(u8, Catcode)`).  Phase 0 replaced the token payload with
   `char`, decodes UTF-8 in the lexer under `xetex`, and added a sparse part
   to the catcode table above 255.  The buffer stays bytes in both
   personalities: a span is a byte range, and `^^` reduction is a byte
   operation in `xetex.web` too.
2. **An OpenType reader already exists** and answers `glyph_id_for_char`
   (cmap), `advance` (hmtx, font units), `glyph_id(name)` (post/charset), and
   `outline(glyph, size)` as a `prelum_type1::Path`.  It reports `Unsupported`
   for CFF2, CID-keyed CFF and a composite glyph that matches component
   points; it reads cmap formats 4 and 12 only (`cmap.rs:41-42`).
3. **The scene already resolves code to a character for text mode** through
   the font program (`prelum-svg`'s `char_for_font`, `lib.rs:283`), not through
   ASCII.  An OpenType font makes that path *shorter*, not longer.
4. **DVI and the scene are separate IRs** (`docs/01-architecture.md`).  XDV is
   a second writer over the same page list, not a second scene.

The one thing that does not exist is a personality.
`grep -rEn 'trait CharModel|trait FontBackend|trait PrimitiveSet|struct Engine'`
over `crates/` finds nothing; `docs/01-architecture.md` describes the shapes and
the code has not needed them, because there is one personality.

## 2. How a personality is selected, and where it is consulted

```rust
pub enum Personality { PdfTeX, XeTeX }
```

It is a value on the interpreter, set once before the format is loaded and
recorded in the format header, so a cached format cannot be used under the
wrong personality.  The CLI exposes it as `--personality pdftex|xetex`.

There is no per-primitive `dyn`: spec 7.2 forbids it, and the three values
`docs/01` sketches are resolved **once**, at construction:

| `docs/01` value | M7 concrete form | consulted at |
|---|---|---|
| `CharModel` | the lexer's read: one byte, or one UTF-8 scalar (`decode_at`; UTF-16 waits for `\XeTeXinputencoding`) | the tokenizer's `next_token` and name scan |
| `FontBackend` | `load`, `metrics`, `set_word` (§4, §6) | the `\font` loader, the word setter |
| `PrimitiveSet` | one static table of `(name, mask, Prim)` | format load |

The primitive table stays a single dense registry with a personality mask per
entry.  `\XeTeXversion` is then *undefined* in a `pdftex` run, which is what
`docs/08` already requires of the LuaTeX names and what packages test with
`\ifdefined`.  Two tables would double the dispatch problem; a mask costs one
`u16` per entry.

Selection does not change the output target.  `-T` is a target choice and
`--personality` is a typesetting choice; conflating them is the mistake
`docs/08` B2 already warns about.

## 3. What actually differs

| | `pdftex` (today) | `xetex` | cost |
|---|---|---|---|
| input | bytes, one per char | UTF-8 by default, UTF-16 via `\XeTeXinputencoding` | decoder + a tokenizer buffer of `char` |
| catcodes | 256 entries | indexed by the character, unbounded (`def_code`, xetex.web:27993) | sparse map above 255 |
| `\font` | `scan_file_name` + `at`/`scaled`, then a TFM | the same scan; the brackets are part of the *name*, and the loader decides (xetex.web:28340-28346) | a second `FontSource` method |
| metrics | `Tfm` (1503 lines) | `hmtx` + `MATH` + synthesised `\fontdimen` | §4 |
| word setting | the lig/kern program, `set_word` | GSUB/GPOS shaping | §6 |
| glyph identity | a TFM code, 0..255 in practice | a 16-bit glyph id | `PlacedGlyph` + XDV |
| box node | `Glyph`, `Ligature` | a *native word*: characters + shaped glyphs | §6 |
| output | DVI, id byte 2 | XDV, id byte 7, opcodes 252-254 | §7 |
| `\pdfoutput` | 0 (docs/08 B2) | does not exist: `grep -c pdfoutput xetex.web` is 0 | nothing to implement |
| primitives | 549 (spec §3.1) | 498 `primitive(` calls, 494 distinct names: 65 `\XeTeX*`, 13 `\U*` | a mask per entry |
| math codes | `\mathcode` packs class, family, 8-bit char | `\Umathcode`, `\Umathchardef`, `\Umathcodenum` take a scalar and a 16-bit family | `MathChar.ch` widens |
| scene | `code` is a TFM code | `code` is a glyph id | one field on `Scene::Font` |

Two rows deserve their own paragraph.

**`\pdfoutput` does not exist under `xetex`.**  `xetex.web` is 34,428 lines and
contains the string `pdfoutput` zero times.  So docs/08 B2's "0, the oracle's
value" is a `pdftex`-only decision; under `xetex` the primitive is undefined
rather than 0, and a package branching on it takes its XeTeX branch.

The mask is not "no `pdf` names", though.  XeTeX defines six — `\pdfpagewidth`,
`\pdfpageheight`, `\pdfsavepos`, `\pdflastxpos`, `\pdflastypos` and
`\XeTeXpdffile` — and no `\pdftexversion`.  The first two are real dimensions
that set the page, and `geometry` and `hyperref` write them, so they belong to
phase 0's primitive list, not to M8.

**The catcode table is unbounded under `xetex`.**  TeX82's `cat_code` is a
256-entry array and `\catcode` rejects 256.  XeTeX's `def_code` computes `p:=cur_chr` then
`p:=p+cur_val` with `cur_val` up to `biggest_usv` (xetex.web:27993-28003), so
the catcode of U+1F600 is addressable and defaults to `other_char`.  A dense
table would be 1,114,112 bytes per catcode table; a sparse map above 255 is
smaller for every document that exists.  Only 0..=255 enter the tokenizer's
48-way `state + catcode` switch, so the hot path does not change.

## 4. The crate boundary

### 4.1 One trait, one enum, one new crate

A new crate `prelum-font` — trait and value types only, no I/O, about 200 lines
— holds:

```rust
pub trait Metrics {
    fn char_exists(&self, code: u32) -> bool;
    fn char_metrics(&self, code: u32, size: Scaled) -> Option<CharMetrics>;
    fn param(&self, index: usize) -> Option<Scaled>;
}

pub struct CharMetrics { width: Scaled, height: Scaled, depth: Scaled, italic: Scaled }

pub enum FontMetrics { Tfm(Tfm), OpenType(Arc<Otf>) }   // Clone + PartialEq
```

Scalar to glyph id is deliberately *not* on the trait.  A TFM code is not a
glyph id and has no such lookup; only the OpenType type has a cmap, so
`Otf::glyph(char)` is a method on the concrete type, used by the shaper and by
the writers that need a gid.  Putting it on the trait would force a lie into
the TFM implementation.

Why an enum *and* a trait: the eqtb needs `Clone` (the save stack restores a
font, so `\font` inside a group must be undoable) and `PartialEq` (`Font`
derives it today, `eqtb.rs:1171`), and `Box<dyn Metrics>` gives neither for
free.  The enum is what `Font.metrics` holds — `Option<FontMetrics>` instead of
`Option<Tfm>` — and the trait is what `prelum-math` sees.  `Otf` is `Arc`-wrapped
so cloning a font is a refcount; `PartialEq` for the OpenType arm compares
program identity, because `\ifx` on two fonts asks *which font*, not whether
two files are equal.

### 4.2 What the engine asks of the metrics type

The reference is XeTeX through FreeType and HarfBuzz
(`refs/engines/tectonic/crates/xetex_layout/src/font.rs`, 602 lines).  It is a C
bridge and cannot be used, but it is a complete statement of the questions.
Each one has a skrifa answer:

| XeTeX asks (`font.rs`) | skrifa 0.45 |
|---|---|
| `map_char_to_glyph(ch)`, 0 when absent | `Charmap::map` |
| `get_glyph_advance(gid)` | `GlyphMetrics::advance_width` |
| `get_glyph_bounds(gid)` | `GlyphMetrics::bounds` |
| height = `bbox.y_max`, depth = `-bbox.y_min` (`font.rs:475`) | the same, from `bounds` |
| italic correction = `max(0, x_max - width)` (`font.rs:403`) | `bounds` and `advance_width` |
| sidebearings: lsb = `x_min`, rsb = `width - x_max` | the same |
| `italic_angle`, `ascent`, `descent`, `cap_height`, `x_height` | `Metrics` over `post`, `OS/2`, `hhea` |
| `num_glyphs`, first and last char, glyph name | `maxp`, `cmap`, `post` |
| an outline for a driver | `OutlineGlyphCollection::draw` with a pen |

The `CharMetrics` TeX needs is exactly `(width, height, depth, italic)`, and the
four numbers come from the four calls above.  Note what is not asked: a
per-glyph advance normalised to 1/1000 em.  Advances stay in hmtx units until
one place converts them, `size / units_per_em`, because the conversion is the
only step where a metric can drift, and one place can be tested against one
table.  It will not be bit-identical to FreeType's 16.16 arithmetic, which is
why phase 1's exit is a glyph-and-position comparison, not a byte one.

### 4.3 Why `prelum-math` stays free of OpenType

Because XeTeX already did it: it turns the `MATH` table into `\fontdimen`
values **at load time** (xetex.web:16751-16868):

```
fontdimen 1  slant            fontdimen 5  x_height
fontdimen 2  space width      fontdimen 6  quad = font size
fontdimen 3  space/2          fontdimen 7  extra_space = space/3
fontdimen 4  space/3          fontdimen 8  cap_height
fontdimen 9  num_font_dimens  (10 + lastMathConstant for a math font)
fontdimen 10.. = get_ot_math_constant(font, k), k = 0..lastMathConstant
```

So `param(i)` is the same question for a TFM and for an OTF, and `prelum-math`
does not change: `symbol_param` and `extension_param` (`convert.rs:2059, 2068`)
keep calling `param(2)` and `param(3)` on `&dyn Metrics`, and TeX's own "22
parameters in family 2, 13 in family 3" check works unchanged.  The `MATH`
table is parsed once, in `prelum-font-otf`, into a `Vec<i32>` — the same shape
as `Tfm::params`.  `unicode-math` then needs `\Umathcode` and friends, not a
math crate change.

The one change `prelum-math` sees is the signature: `MathFonts::font` returns
`(u16, &Tfm)` today (`fonts.rs:71`) and must return `(u16, &dyn Metrics)`.
That is a type change in `fonts.rs`, `Families` and the two `param` helpers; it
adds no dependency and mentions OpenType nowhere.

### 4.4 Blast radius, measured

`Font.metrics: Option<Tfm>` is read at **28 sites in 10 files**:
`prelum-expand` (7 files), `prelum-par`, `prelum-format`, `prelum-cli`.  About
half are `\fontdimen` and diagnostics, which want `param`; the rest are
`char_info` and `char_exists`.  All of them keep working through the trait
except `set_word`, which is the TFM lig/kern program and has no OpenType
meaning (§6).

### 4.5 skrifa, or the reader we have

A3 already says "reuse `skrifa`/`read-fonts`".  Measured: `skrifa` **0.45.1**
with `read-fonts` **0.42.1** is in the local cargo cache and builds offline —
10 packages, 12.35 s for the host, 12.25 s for `wasm32-unknown-unknown`, from
`cargo build --offline` on a scratch crate.  (`skrifa` 0.42.1 is cached too, but
it pins `read-fonts` 0.39.2; there is no reason to take the older pair.)
`read-fonts` 0.42.1 has 52 table modules and no `math` module, so the `MATH`
table stays ours either way.

`prelum-font-otf` stays for three jobs skrifa does not do: it keeps the
*program* (`Font::program()`), it maps names to glyphs through `post` and the
CFF charset (which is how the pdftex personality's Type 1 encodings already
work), and it is the reader the SVG outlines path was built against
(`prelum-cli`'s `Program::OpenType`).  Metrics and outlines come from skrifa; the crate keeps the
program, the names and its tests.  What it stops doing is cmap: formats 4 and
12 are 97 lines of table walking, skrifa has all of them, and the two must not
disagree about which glyph U+FB01 is.

## 5. The cmap path

```
Unicode scalar  --cmap-->  glyph id  --hmtx-->  advance (font units)
                               |                      |
                               +--glyf/CFF bbox--> height, depth, italic
                               +--outline------->  Path (scene, or PDF)
```

One function, and its behaviour is the personality's:

- `pdftex`: `code` is a TFM slot.  The encoding maps it to a name and the name
  to a glyph (`Library::unicode`), which is the existing path.
- `xetex`: `code` is a scalar, `Charmap::map` gives the gid, `hmtx` gives the
  advance.  A scalar with no glyph is TeX's `char_warning` — a missing character
  is a diagnostic, not a zero-width glyph — and glyph 0 is never substituted
  silently.

Shaping attaches **after** this path, at the word setter, and it replaces the
`code -> advance` step with `cluster -> [glyph, advance, offset]`.  Nothing
before the word setter knows; nothing after it sees a character.

## 6. Shaping: one seam, one new node

### 6.1 Where the seam is

The engine sets a word in one function today — `set_word(&tfm, &chars,
start_at_boundary) -> Vec<Piece>` (`prelum-font-tfm/src/word.rs:69`) — called
from four places:

| caller | line |
|---|---|
| the interpreter's word builder | `prelum-expand/src/interp/lig.rs:69` |
| paragraph re-setting after a hyphen | `prelum-par/src/lib.rs:909, 916` |
| `\text` inside a formula | `prelum-math/src/text.rs:88` |
| a text run in an mlist | `prelum-math/src/convert.rs:1875, 1884` |

`FontBackend::set_word` is that seam.  The `pdftex` implementation is
`prelum_font_tfm::set_word` unchanged.  The `xetex` implementation is
`shape(font, chars, script, language, features) -> Vec<ShapedGlyph>`, and in
phase 1 — before any shaper exists — it is the trivial one: one glyph per
character, advance from `hmtx`, no offsets.  That is worth saying plainly,
because phase 1 then already produces a shaped glyph array and phase 2 only
changes the function behind it.

### 6.2 The node

TeX's `Glyph` and `Ligature` nodes cannot hold a shaped run: one glyph may
stand for several characters (`fi`), one character may take several glyphs
(decomposition), and the visual order may differ from the logical one.  XeTeX's
answer is a node of its own, a *native word* holding the characters and the
glyph array, and that is the answer here:

```rust
Node::Word(Word)          // new variant, built only by the xetex personality

pub struct Word {
    pub font: u16,
    pub chars: Vec<u32>,          // logical order: showbox, hyphenation
    pub glyphs: Vec<ShapedGlyph>, // visual order
    pub dims: Dimensions,
    pub right_to_left: bool,
}

pub struct ShapedGlyph {
    pub glyph: u16,
    pub advance: Scaled,
    pub x_offset: Scaled,   // GPOS mark placement; 0 in phase 1
    pub y_offset: Scaled,
    pub cluster: u32,       // index into chars
}
```

`Ligature.components: Vec<u8>` is *not* widened for this.  Its four readers —
`\showbox` (`show.rs:232`), hyphenation (`par:778, 841`) and the format codec
(`codec.rs:385`) — keep seeing 8-bit components, because a TFM ligature is an
8-bit construct and stays one.  A native word is a different node with a
different meaning, which is why the byte gates cannot move.

The cost is measured by the code that walks nodes: `prelum-par` (collect
characters at 778 and 841, re-set a slice at 879-916), `show.rs` (printing) and
`codec.rs` (format).  Four files, not the ten that widening `components` would
touch.

## 7. The scene and the two writers

### 7.1 What the scene carries

```rust
pub struct PlacedGlyph {
    pub code: u32,        // pdftex: a TFM code.  xetex: a glyph id.
    pub advance: Scaled,
    pub x_offset: Scaled, // 0 unless a shaper placed it
    pub y_offset: Scaled,
}
```

`Scene::Font` gains one field so the writer knows how to read `code`:

```rust
pub enum CodeSpace { Tex, GlyphId }
```

`Op::Text` gains `text: Option<Vec<u32>>`: the characters as written, present
only for a shaped run.  That field exists because **text mode cannot invert a
substitution**: `fi` is one glyph, and no reverse cmap returns the string the
author wrote.  So:

| writer | `pdftex` | `xetex` |
|---|---|---|
| SVG `--text` | code to character (existing `char_for_font`) | `text` as written; the embedded font shapes it |
| SVG `--outlines` | code to Type 1 glyph | glyph id to a skrifa outline |
| XDV | `set1`..`set4` | `set_glyphs` (253) |
| PDF (`docs/13`) | Type 1 + `/Encoding` | CIDFontType0 + Identity-H |

The alternative — reverse-mapping glyph ids for text mode — was rejected
because it silently rewrites the document's text (`fi` becomes two characters),
and text mode's whole justification is that the output is the text the author
set.

### 7.2 XDV

XDV is DVI with an id byte and three opcodes (xetex.web:13890-13940):

```
define_native_font 252  k[4] s[4] flags[2] l[1] name[l] index[4]
                        + rgba[4] (COLORED) + extend[4] + slant[4] + embolden[4]
set_glyphs         253  w[4] k[2] xy[8k] g[2k]
set_text_and_glyphs 254 l[2] t[2l] w[4] k[2] xy[8k] g[2k]
preamble id byte   7    (TeX82 writes 2)
```

`prelum-dvi` cannot write it today for two measured reasons: `ID_BYTE` is 2,
and `character()` writes `ch & 0xff` after a single `SET1`, so a 16-bit glyph
id does not fit.  Font numbers are also `u8` (`number()`), so a document with
more than 256 fonts collides silently; XDV's `k[4]` removes that limit as a
side effect.

`-T xdv` is the only DVI-family target the `xetex` personality has (docs/08
C3), because a native font cannot be written with `fnt_def` + `set1`.  A
`xetex` run asked for `-T dvi` is refused with a diagnostic instead of writing
a file `xdvipdfmx` will misread.

## 8. Phases

Each phase ends with something a gate can decide.  Nothing is done because it
compiles.

| phase | content | exit check |
|---|---|---|
| **0. input and plumbing** | UTF-8 decode; catcodes above 255; `Personality`; `\XeTeXversion` and `\XeTeXrevision`; masks on the primitive table | `\ifdefined\XeTeXversion` is false under `pdftex` and true under `xetex`, and `\ifdefined\pdfoutput` the other way; a file with U+00E9 yields one character token of code 233 under `xetex` and two byte tokens under `pdftex`, with the same file under `pdftex` otherwise unchanged; `\catcode`é=13` works under `xetex` (and U+1F600's catcode is addressable) |
| **1. cmap, advances, outlines** | `Otf` metrics; `\font\x="[file.otf]"`; `FontMetrics`; `PlacedGlyph` offsets; `CodeSpace`; the XDV writer; SVG via skrifa | a Latin document in an OTF has the same glyph ids as `xelatex`'s XDV, the same page count, and glyph positions within one scaled point; `xdvipdfmx` accepts the file and the page rasterises within `docs/02`'s 0.05 %; `--outlines` draws the same page from skrifa |
| **2. shaping** | `rustybuzz` behind `set_word`; `Node::Word`; `Op::Text.text`; clusters and offsets | `fi`, kerning and a GPOS case match a HarfBuzz fixture table; an Arabic sample's glyphs and advances match it; the `pdftex` corpus is byte-identical to before the phase |
| **3. fontspec, unicode-math** | the `\XeTeX*` primitives `fontspec` tests; `\Umathcode`, `\Umathchardef`, `\Umathcodenum`, `\Udelcode`; `MATH` | T3 (50 TikZ-in-article documents) passes under `xetex`; an `unicode-math` formula matches `xelatex` at the pixel gate; T3 still passes under `pdftex` |

Phase 0 is deliberately separate.  It is the only phase that touches the
tokenizer, and a tokenizer change is the one change that can move every byte
gate at once.

The `\hbox` half of phase 0's original check is a **phase 1** check, not a
phase 0 one: a glyph needs metrics, and U+00E9 has none in a TFM, so no node
can be built for it until the OpenType metrics path exists.  Phase 0 checks
the same fact one layer lower, on the token stream and the catcode table
(`tests/personality.rs`), where nothing depends on a font.

**Status 2026-11-28: phases 0 and 1 are in.**  Phase 0 is `badfaed`, phase 1
is `c15fa2a`; the parts of phase 1's exit check that can be run here were run,
against `xetex` rather than `xelatex` because the document needs no format:
for `\font\x="[lmmono12-regular.otf]" at 10pt \x A` the reference writes
`define_native_font` with size 655360 and one `set_glyphs` run of
`w=337510 gids=[27] xy=[0,0]`, and the port writes the same three numbers.
`xdvipdfmx` accepts the port's file and produces a PDF, which the end-to-end
test asserts.  Two departures from the design, both recorded in the code:
the `Metrics` trait is wider than 4.1's three methods because `prelum-math`
really asks for `char_info`, `lig_kern`, `extensible`, `kern` and `param`;
and the cmap lookup is not on the trait, because a TFM code is an encoding
slot with no such question.  At phase 1, shaping and the `set_text_and_glyphs`
half of the writer were untouched: one character was one glyph.

**Status 2026-11-28: phase 2 is in.**  `prelum-shape` holds rustybuzz behind
`shape(&OtfFont, &[u32]) -> Shaped`; it is the only crate that links
rustybuzz, so `cargo tree -p prelum-math` and `cargo tree -p prelum-svg`
do not contain it.  `set_native_word` shapes the whole run once and builds
`Node::Word`; the characters stay beside the glyphs for `\showbox` and for
the hyphenation pass, which sets a broken native word again through
`prelum_par::Reshape` (xetex.web:21590).  XDV gains opcode 254,
`set_text_and_glyphs`, with the UTF-16 text and the same positioned glyphs
`set_glyphs` carries; SVG text mode writes `Op::Text.text` as written and
outlines mode draws each glyph at the shaper's offset.  The exit check uses
Lin Libertine: `fi` is `f_i` (glyph 2713 through GSUB and `post`), the
class pair `AV` is 229 units narrower, and `x` + U+0301 is the GPOS anchor
(915, -74) measured from the mark's own pen.  The pdftex corpus is unchanged:
the SVG bytes of `main-body`, `tutorial` and `library-math` are identical
before and after, and the trip frontier stays at 72.

**Status 2026-11-28: phase 3 is in.**  All 65 `\XeTeX*` names are bound
under `xetex` and none under `pdftex`.  Fourteen are parameters whose
value is the document's: the eleven integer state variables (with
`\XeTeXhyphenatablelength` starting at 63), `\XeTeXlinebreakskip` as
glue, `\XeTeXinterchartoks` as a sparse list keyed by the two
classes, and `\XeTeXcharclass` as an assignment on the space-factor table.  `\XeTeXcharglyph` and
`\XeTeXfonttype` answer from the loaded font; the other font inquiries scan
the arguments the reference scans and answer zero for the OpenType layout
tables the reader does not expose, which is a value rather than a claim.
`\XeTeXpicfile`, `\XeTeXpdffile`, `\XeTeXglyph` and the three
encoding/locale commands stop the run with `Unsupported`.  The thirteen
`\U*` names are eleven aliases of the `\XeTeX` spellings -- so
`\ifx\Umathcode\XeTeXmathcode` is true, as in `xetex.web:27875` -- plus
`\Uchar` and `\Ucharcat` as converts.

The Unicode math code is XeTeX's 32-bit field: class in bits 21..23, family in
24..31 and the scalar in 0..20 (`xetex.h:79-85`); the fifteen-bit
`\mathcode` packing is its narrow view.  The table lives in `Eqtb` as a
`BTreeMap<u32, u32>` beside the 256 dense entries, the shape F11 chose for
catcodes: `\mathcode` keeps writing the dense table under `pdftex`, and
under `xetex` both spellings write the map.  `Meaning::MathChar` widened
to `u32`, and the format version is 7.

The MATH table is read in `prelum-font-otf`: the 56 constants (the three
percentages unscaled), the italic corrections, the top-accent attachments and
the math-kern tables.  `\fontdimen9` is 65 and `\fontdimen10..65` are the
constants; `Metrics::mathsy_param` and `mathex_param` answer the
TFM-numbered view XeTeX's `get_native_mathsy_param` gives, and their default
is `param`, so a TFM is unchanged.  Variants and glyph assemblies are not
read.  Exit: a wide `\Umathcode` survives a group and a dump; the constants
match `xelatex`'s (fontdimen 10 = 70, 15 = 163840, 22 = 189399, 65 = 60); a
fraction and a superscript in Latin Modern Math match `xetex`'s `\showbox`
to the scaled point; and `library-math`'s 17 SVGs are byte-identical to
`ff957c0`'s.

**Status 2026-11-28, the acceptance side: `latex.ltx` builds under `xetex`,
and an `article` sets.**  Four things stood between phase 3 and that, each
found by trying it rather than by reading:

- LaTeX's engine test looks for `\pdffilesize` or, failing that,
  `\filesize`; XeTeX spells the pair `\strcmp` and `\filesize`
  (xetex.web:13532), and the port had only the pdfTeX names.
- expl3's catcode tables assign `\lccode` and `\sfcode` over every Unicode
  scalar, so the code tables had to go wide (F12's revision).
- expl3 asks `\shellescape` (xetex.web:9998), not `\pdfshellescape`.
- LaTeX's TU branch asks for `[lmroman10-regular]:mapping=tex-text`, so a
  bracket name carries a feature list after a colon, and the extension may
  be missing: `[file]` is tried as written, then with `.otf`, `.ttf` and
  `.ttc`, both in the engine and in the CLI's writer lookup.  The feature
  list itself is parsed and dropped -- the shaper runs the font's default
  lookups -- which is the honest state until features are applied.

The result: `/tmp/xfmt5` builds from `latex.ltx` with no `!` line, and
`\documentclass{article} ... Hello $x^2$ and \textbf{bold}.` compiles to a
13,448-byte SVG with every glyph an outline.  What is still missing for T3
under `xetex` is the corpus run itself, and the pieces M7's phase list names
as unsupported: the six extensions, the four math primitives, variants and
assemblies, a family index above 15, and `\XeTeXinterchartoks` inserting
tokens rather than only storing them.

## 9. Out of scope

- Graphite and AAT.  `fontspec` can ask; the answer is a diagnostic.
- Variable font instancing.  A variable font is read at its default instance;
  `\XeTeXfontweight` and axes are later work.
- Fontconfig and system fonts by name.  Only `[file]` resolves; a bare name is
  an error, because a document that depends on the machine's font list is not
  reproducible.
- CFF2, CID-keyed CFF, vertical layout, and bidi beyond what the shaper gives.
- PDF embedding of OpenType subsets.  `docs/13` owns that, and it is M8.

## 10. Open questions

1. **Does `\the\font` print the file name or the full spec?**  XeTeX prints
   the name in quotes, then ` at ` the size, and switches the quote character
   when the name contains one (xetex.web:28415-28430).  Cheap to match; decide
   when an OTF document's transcript is first compared.
2. **`\fontdimen` writes on a native font.**  XeTeX allows writing the eight
   synthesised values and grows the parameter list for the last font
   (`find_font_dimen`, xetex.web:13483).  It matters only if a package writes
   them; nothing in `fontspec` does.
3. **Which of the 65 `\XeTeX*` primitives are real.**  Proposal: implement the
   ones a package tests with `\ifdefined`, and let the rest exist but report
   "not supported" when called, so the test and the failure are both honest.
4. **Format portability.**  A format built under one personality is refused
   under the other.  Cheap and correct; one format for both would need every
   primitive index to be personality-relative.
5. **The size a native font gets with neither `at` nor `scaled`.**  The port
   uses 10pt, and `xetex` agrees for DejaVuSerif (2048 units per em),
   Philokalia and Sparks: `size 655360`.  But dvisvgm's test
   `lmmono12-regular.otf` gets `size 789381` -- 12.045pt, which is
   `12 * 72.27 / 72`, i.e. 12 big points -- and its name table says
   "LMMono12".  Something in the reference derives a design size from the
   font; until that is understood the port keeps 10pt and says so.
5. **The text-mode parity claim.**  `docs/02` compares text mode's string and
   anchor, not its glyph shapes.  Under `xetex` the browser shapes the string
   with the embedded font's own GSUB, so the comparison is about the same
   string and the same advances — but only if the browser's shaper and ours
   agree.  Where they do not, outlines mode is the gate.
