# 01 — Architecture

## Pipeline

    bytes
      │  L0  input: encoding, line ends, \endlinechar
      ▼
    tokens  (catcodes, \par)
      │  L1  expansion: macros, registers, conditionals, \halign preamble
      ▼
    box list  (hlist / vlist / glue / penalty / rule / whatsits)
      │  L2  line breaking (paragraphs), page breaking (\output)
      ▼
    page list  (one page: vertical list + marks + insertions)
      │  L3  scene lowering: fonts, colour, specials, anchors
      ▼
    scene  (ordered draw ops — the device-neutral IR)
      │  L4  resolve: transform, style, text, geometry
      ▼
    SVG

    page list ──L3d──▶ DVI / XDV      (serialise the box list, not the scene)

L0–L2 are the TeX engine. L3 is where TikZ's `\special` and `\pdfsavepos` land.
L4 is the only device-aware layer, and it is shared by every future target.

Two writers, over two different IRs, and the difference is not cosmetic:

- **`scene → SVG`** — the product path. The scene is resolved (absolute
  coordinates, resolved styles), so the writer is a dumb serialiser.
- **`page list → DVI/XDV`** — a supported target (`-T dvi`), and the parity
  contract. It serialises the *unresolved* box list, because byte parity
  requires TeX's exact op sequence: `set_glue` with an explicit ratio,
  `push`/`pop`, `fnt_def` in definition order, `right1..4`/`down1..4`
  movement widths. A resolved scene has already flattened all of that into
  absolute positions, and re-deriving it would produce a visually equivalent
  but different DVI.

Consequence: **the page list must be retained after lowering**, not discarded.
It is the input to the DVI target and to the debugging replay; only the scene
is cacheable as a final product.

## Personalities

pdfTeX and XeTeX share the entire L0–L2 core. They differ in exactly three
places, and nowhere else:

    trait CharModel   { fn decode(&self, &[u8]) -> Vec<char>; }        // 8-bit vs UTF-8/16
    trait FontBackend { fn metrics(..); fn shape(..) -> Vec<Glyph>; }  // TFM metrics vs OpenType
    trait PrimitiveSet{ fn lookup(&self, name: &str) -> Option<Prim>; }// \pdf* vs \XeTeX*

    struct Engine { core: TeXCore, chars: Box<dyn CharModel>,
                    fonts: Box<dyn FontBackend>, prims: Box<dyn PrimitiveSet> }

There is **no `OutputBackend` trait**: a target is a writer over an IR, never a
personality. That is why adding DVI and later PDF does not touch L0–L2 — and
why the two writers attach to different IRs (see the pipeline above) without
either one needing to know about the other.

## Why the box list is the real IR, and DVI is not

DVI is a 1979 encoding of "set this 8-bit character, move, draw a rule". Colour,
images, links and Unicode identity all live in opaque `\special` strings. It is
a good *contract* (deterministic, small, comparable byte-for-byte) and a bad
*representation*.

So:

- The **product path** is `page → scene → svg`, and it never goes through DVI.
- `dvi::write(page)` is a **supported target** (`-T dvi`), useful for
  debugging (it is the most inspectable artefact the engine can produce) and
  required for byte parity against `pdftex`. It writes the *page list*, not the
  scene.
- `dvi::read` replays a reference DVI to locate the first divergent page, and
  is the reason a DVI output mode pays for itself: without it, a divergence is
  a byte offset, with it, it is a page and a node.

Because DVI is a contract and not a representation, the DVI target is
**allowed to be lossy about things DVI cannot express** (colour, links, images
become `\special`s or are dropped with a warning). That is not a bug in the
target; it is what the format is.

## The scene IR

    enum Op {
        Group { transform, clip, opacity },        // nesting
        Path  { points, closed, fill, stroke, dash, cap, join, width },
        Rect  { .. }, Ellipse { .. },              // kept distinct: SVG has elements for them
        Text  { pos, anchor, runs: [StyledRun] },
        Image { href, box, fit },
        Anchor{ id, href },
        Page  { id, size },
    }

Rules:

1. **Order is meaning.** No pass may reorder ops.
2. **Shape kinds are preserved.** `Rect` is not lowered to `Path` — TikZ targets
   need "this is a node", and byte parity needs `<rect>`.
3. **Text carries resolved metrics**, never "draw this string at x".
4. **Non-drawing ops are first class** (`Role`, `Anchor`, `ObjId`): they decide
   grouping and identity without emitting bytes.

## Incrementality

Two layers, answering two different questions. Both are load-bearing; either one
alone is not "incremental".

### Evaluation — content-addressed memoisation (the Typst / `comemo` model)

Every layout function is pure and takes digests:

    layout_paragraph(tokens: Digest, font_state: Digest, params: Digest) -> Lines
    break_page(items: Digest, page_params: Digest)                       -> Page
    lower_page(page: Digest, env: Digest)                                -> Scene
    write_svg(scene: Digest, target: Digest)                             -> Bytes

The dependency graph is **implied by the digests**, not maintained as an
invalidation list. Edit one paragraph: its token digest changes, so its `Lines`
recompute, so the pages containing it recompute, so their scenes recompute — and
every other node is a hit. Nothing has to remember that a page depends on a
paragraph. (Contrast rtcl's epoch counters, which work but need 35 mutation
sites kept in step by hand — `docs/05-rtcl-notes.md`.)

The discipline is the whole trick: **a memoised function must not read mutable
engine state.** Everything it depends on arrives as an argument carrying a
digest. A hidden read is a silent cache bug, and the type signature is the
enforcement.

| Level | Unit | Key | Typical hit |
|---|---|---|---|
| L2a | font metrics | `H(font_id, size, text)` | every re-layout |
| L2b | paragraph → lines | `H(tokens, font state, \hsize, \parfillskip, …)` | typing in one paragraph |
| L3 | page list → scene | `H(page list, env, target version)` | style-only edits |
| L4 | scene → SVG | `H(scene, target version)` | re-export |

### Delivery — diff and patch (the virtual-DOM model)

Recomputing less is only half of it. The other half is that a consumer should
not re-read the page:

    Scene::diff(&old, &new) -> Patch     // Insert / Remove / Update, by op index

An editor applies the patch to a retained canvas. This is the React move applied
to a page: compute the new tree, diff it against the retained one, ship the
minimal edit. It also gives the "geometry unchanged → do not rewrite the file"
short-circuit a precise form: **an empty patch means the bytes are identical.**

Consequences worth designing for now, because they are hard to retrofit:

- ops need a stable identity within a page (index plus a source-path tiebreak),
- the patch must be serialisable, because it crosses a wasm boundary,
- the writer must be deterministic *at the rounded precision* (see E4 in
  `docs/08-open-decisions.md`), or an unchanged op diffs as changed.

### Convergence is a fixed point, not a special case

LaTeX's multi-pass (`\write`, `\label`, `\ref`, toc) is a fixed point over
document state. Model it as one more memoised value, `document_state(aux_digest)`.
If the fixed point does not move, the next pass is a cache hit and the run is
skipped — not because we cached "the aux file", but because the value did not
change.

### What is deliberately not attempted

Incremental layout of global algorithms (page breaking with floats). Re-run the
algorithm, reuse the measurement cache, compare digests.

## Why `\pdfsavepos` is easier here than in pdfTeX

TikZ's `remember picture` and `overlay` need absolute positions of nodes on the
page. pdfTeX implements this by writing the position into the PDF and reading it
back on the next pass. Prelum owns the page list: the position is known during
L2, so the first pass already has it. The "two passes to stabilise overlays"
problem disappears — one of the few places where a new engine is genuinely
better than the old one.

## Module map (target)

Start with four — `prelum-input`, `prelum-core` (expand + box + math + align),
`prelum-scene`, `prelum-cli` — and split only when a crate earns it. The
finer split below is where it should end up, not where it starts.

    crates/
      prelum-input       L0
      prelum-expand      L1
      prelum-box         L2: boxes, glue, line/page breaking, hyphenation
      prelum-math        L3: math lists, styles, spacing (standalone)
      prelum-align       L2: \halign/\valign
      prelum-io          L2: \write/\read/\special/\shipout
      prelum-format      \dump / undump
      prelum-font-tfm    TFM metrics + map/enc (pdftex personality only)
      prelum-font-otf    OpenType metrics, outlines and shaping (sfnt, hmtx, glyf, CFF)
      prelum-scene       L3/L4 IR and resolve
      prelum-svg         Scene -> SVG (product writer)
      prelum-dvi         page list -> DVI/XDV, and a reader for replay
      prelum-kpse        file resolution behind a trait (host provides the FS)
      prelum             the library facade
      prelum-cli
