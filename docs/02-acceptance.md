# 02 — Acceptance: TikZ end-to-end

The engine is accepted when a TikZ figure compiled by Prelum matches the same
figure compiled by the reference toolchain, under the rules below.

## Reference pipeline

    xelatex -no-pdf fig.tex
    dvisvgm --font-format=woff2 fig.xdv   # text + embedded subset  <- our default
    dvisvgm --no-fonts fig.xdv            # outlines                <- --outlines

Both are generated, and each is compared against the Prelum mode that produces
the same shape.  Comparing text against paths would measure the renderer, not
the engine; comparing text against text and paths against paths does not.

The two modes also localise failures: a text-mode failure with an outline-mode
pass points at text layout or font embedding, and the reverse points at glyph
extraction.

### What dvisvgm 3.6 actually emits (measured, not assumed)

| | text mode | outline mode |
|---|---|---|
| root | `width='159.402242pt' height='574.784558pt'` | same |
| viewBox | tight content bbox, 6 decimals, pt | same |
| glyphs | `<style>@font-face{src:url(data:application/x-font-woff2;base64,...)}` | `<defs><path id='g0-47'/>` + `<use>` |
| text | `<text class='f1' x='76.712329' y='62.764633'>Hello</text>` (y = baseline) | — |

Without `--font-format`, text mode emits SVG 1.1 `<font>`/`<glyph>` elements,
which are deprecated and unsupported by every modern renderer (resvg included).
Prelum MUST NOT emit those; it emits `@font-face` with an embedded woff2 subset.

For the pdfTeX personality the reference is:

    pdflatex -output-format=dvi fig.tex
    dvisvgm --no-fonts fig.dvi

## Environment

The oracle is a real TeX Live installation, not a reference tree: `latex.ltx`,
`plain.tex` and `tikz.sty` are *generated* artifacts, and `refs/macros/latex2e`
contains only the `.dtx` sources they are built from.  Do not try to run the
corpus out of `refs/`.

The versions the gates are written against (record them in every report; a
toolchain bump is a re-baseline, not a silent pass):

    pdfTeX 3.141592653-2.6-1.40.28 (TeX Live 2025)
    XeTeX  3.141592653-2.6-0.999997 (TeX Live 2025)
    dvisvgm 3.6
    pgf 3.1.11a (2025-08-29)

    kpsewhich plain.tex   -> /usr/share/texlive/texmf-dist/tex/plain/base/plain.tex
    kpsewhich latex.ltx   -> /usr/share/texlive/texmf-dist/tex/latex/base/latex.ltx
    kpsewhich tikz.sty    -> /usr/share/texlive/texmf-dist/tex/latex/pgf/frontendlayer/tikz.sty

## Corpus

| Tier | Contents | Gate |
|---|---|---|
| T0 | `refs/engines/texlive-source/texk/web2c/triptrap/trip.tex` (plain TeX) | byte-identical DVI against `pdftex` |
| T1a | `codeexample` blocks in the `tikz-*`, `base-*`, `tutorial*`, `pgfkeys`, `pgffor` chapters — 1,516 blocks | structural equality |
| T1b | the rest of `refs/macros/pgf/doc/generic/pgf/pgfmanual-en-*.tex` — 2,873 blocks in total, 131 chapters, versioned with the pin | structural equality |
| T2 | 200 blocks sampled from T1a to span the drawing primitives | pixel equality |
| T3 | 50 documents using TikZ inside `article`/`beamer` | pixel equality |
| T4 | pgf libraries: `arrows.meta`, `decorations`, `shapes.geometric`, `positioning`, `calc`, `matrix`, `chains`, `patterns`, `shadings`, `trees` | pixel equality |

The manual is the honest corpus: its examples are the *definition* of the
features, they are maintained by the pgf authors, and they ship with the pin.
Extract them with a script (pgf's own `doc/generic/pgf/extract.lua` shows the
block boundaries); do not hand-copy figures into the repo.

The split is the milestone boundary, not a convenience:

- **M5 = T1a + T2.**  The core language: paths, nodes, arrows, scopes,
  transformations, coordinates, pics, matrices, trees, plus the key/value
  machinery (`pgfkeys`) and iteration (`pgffor`) they rest on.
- **M6 = T1b + T4.**  The libraries: `arrows.meta`, `decorations`,
  `shapes.geometric`, `positioning`, `calc`, `patterns`, `shadings`, …

A hand-picked figure proves nothing about `positioning` interacting with
`decorations`, which is why neither milestone is allowed a curated set.

## Comparison

### 1. Structural

Normalise both SVGs first:

- expand `<use>` into the referenced `<path>`,
- resolve CSS classes into attributes,
- drop `id`, `class`, `data-*`,
- sort nothing (order is meaning),
- round coordinates to 3 decimals.

Then require: same page count, same `viewBox` within 0.01 pt, same element
sequence (`g`/`path`/`rect`/`ellipse`/`image`), and per element the same geometry
within 0.05 pt.  In text mode the sequence includes `text`, and the compared
content is the string plus its anchor and baseline, not the glyph outlines.

### 2. Pixel

Rasterise both normalised SVGs with `resvg` at 300 dpi on a white background.

    pass  if  differing_pixels / total_pixels <= 0.0005
          and the ink is in the same place

A pixel *differs* when a channel is off by more than 8/255, the
antialiasing slack.  That slack is not also a per-pixel bound, and neither
is any other: two rasterisers flattening the same curve land a few units
apart on its edge, and a corner whose edge lands a hundredth of a point
apart lights two pixels fully on one page and not on the other -- 255/255
from a rounding.  What separates a rounding from a wrong drawing is *area*:
a missing stroke, a wrong colour or a shape in the wrong place covers
hundreds of pixels, and the 0.05% bound is what catches it.  The largest
difference is reported with every run, and judged by no one.

Measured: over `base-paths` the failing mode was a single block whose text
was in the wrong place (an ink box 300 pixels narrower), and over
`tikz-shapes` every remaining failure is either an ink box that differs or
more than 0.05% of the page; the seventeen blocks that differ in two to a
hundred and forty-seven pixels at 255/255 are corners, and their drawings
are not wrong.

A failure must be reported with a crop of the first differing region and the
index of the first divergent scene op — never just "differs".

#### The fallback readers

dvisvgm cannot draw a page whose fills are PostScript -- a shading is left
unpainted, a fading's mask is dropped -- so such a block is measured against
another reader: the same DVI through dvips and Ghostscript, or pdflatex's own
PDF through poppler, mupdf and torcular.  Those rasterisers fit the *hinted*
Type1 outlines to the pixel grid, while resvg draws ours as plain coverage, so
their edges carry a sampling phase ours do not.  At 300 dpi a scriptsize stem
is two pixels wide and half of them are an edge; at 600 the stem is four pixels
and the edge's share halves.  A difference that is really there -- a fill in the
wrong colour, a shape in the wrong place -- keeps its share at any grid: the
band it leaves keeps its width in points and the box it is measured against does
too.  The fallback readers are therefore read at 600 dpi; the comparison against
dvisvgm, which is two unhinted outlines with no phase between them, stays at
300.

T3 (the 50-document gate) keeps a short, named list of blocks whose ink is
almost all antialiased edge -- a dense hatch, a page that is a single glyph.
There the fallback reader's device-space steps (text origins rounded to whole
pixels, hinted stems, a coverage gamma over 4x-sampled coverage) are the whole
difference, and no expression of the same drawing in SVG can carry them.  Such
a block is reported as `KNOWN (reader)` with the step named and the fraction
measured, and only while it stays within a recorded ceiling; a moved ink box,
or a fraction past the ceiling, is a failure again.  A KNOWN block is never
counted as a pass.  The list lives in `tools/t3-pixels.py`; the measurements
behind each entry are in `docs/15-gaps.md` section 3.

### 3. Fonts

The failure mode differs by mode, which is another reason to run both:

- **Outline mode**: a font mismatch shows up as *geometry*, never as a missing
  glyph. A missing glyph gives a large, localised pixel diff — the intended
  signal.
- **Text mode**: a missing glyph shows up as a *rendering fallback* (a
  different font, or tofu), so the rasteriser must be given the same font set
  on both sides. The comparison therefore loads the embedded subsets from each
  file, not the system fonts; otherwise it measures the machine, not the
  engine.

## What is *not* compared

- Attribute order, whitespace, number formatting (unless we claim byte equality
  for a specific case).
- Comments, metadata, `<title>`/`<desc>`.
- Element ids.

## Named reference defects

The pixel gate compares against `dvisvgm --no-fonts`.  Where the reference
itself cannot represent what the DVI asks for, the block is reported as
`SKIP (reference)` with the defect named, never as a failure — a comparison
the reference cannot make is not evidence about the drawing.  The defects the
gate knows, each detected from the reference's own SVG:

| The reference | What it cannot draw |
|---|---|
| writes no `<mask>` | a fading (`\pgfsetfading`) is left out |
| writes no `<linearGradient>`/`<radialGradient>` | a shading's fill is a PostScript pattern |
| puts a `clip-path` on a `<clipPath>` | SVG has no such attribute, so the inner clip is lost and the content it confines spills out |
| writes a stroked tile path with no `stroke-width` | the width the `PaintProc` inherits becomes SVG's default 1 |
| draws a `stroke-linejoin='bevel'` where the page asked for a round join | PostScript's join code 1 is round, and every corner of a thick polyline comes back cut |

A block that still matches despite one of these is still a pass: the defect
is consulted only when the verdict would otherwise be a failure.  But a
defect is not a free pass either: every block that comes back as a skip is
put to the two readers below, and if they both disagree with us the block is
a failure.  Without that rule the list of defects would keep growing and
hide whatever is behind it -- it did: forty-five of the fifty shaded blocks
were skipped as "the reference draws no gradient" and differ from the
printed page by up to 4.9%.

One difference is normalised rather than skipped.  dvisvgm converts a
`color cmyk` special through a colour profile and a `ps: ... setcmykcolor`
with the subtractive formula, so the same ink is two colours in its own
output: `0 0 0.8 0.2` comes back as `#cc0` from one block and `#d7c945` from
another.  The printed page has one answer (Ghostscript's, which the engine
draws), so before the pages are compared the reference's colours are put in
that space -- but only those the DVI's own specials name, so a wrong colour
is still a wrong colour.

The list cannot be complete, because dvisvgm is a reconstruction and each gap
is found one block at a time.  So a failure is put to other readers of the
same document before it stands:

1. **The printed page** -- the same DVI through `dvips` and Ghostscript.
2. **The engine's own reading** -- the same source through `pdflatex`, drawn
   by poppler.

Both are loose: their outlines are hinted differently from ours and land a
few tenths of a percent of the page away on a dense drawing, and the second
is a different engine reading the same document.  Neither can therefore pass
a block; they can only overturn a failure, and the block is then reported as
`SKIP (reference)` with the number that overturned it.  The second exists
because PostScript has no constant alpha: Ghostscript cannot composite a
transparency group, and dvisvgm does not run the `pdfmark` that defines one,
so a page that uses either is beyond both of the first two readers.

## Byte-level gates (engine-only, no TikZ)

| Check | Contract |
|---|---|
| `trip.tex` → DVI | byte-identical to `pdftex` |
| `plain.tex` → DVI | byte-identical |
| `latex.ltx` → format | Prelum must dump its own `.fmt`; `show` output identical |
| `article` class → DVI | byte-identical |

DVI is used here because it is deterministic and has no timestamps. SVG is never
compared byte-for-byte against a reference, because no reference emits our SVG.

## CI shape

    cargo test                     # unit + structural scene tests
    cargo test -- --ignored        # T0..T4 corpus, oracle required
    tools/trip-compare.py          # the complaint sequence against trip.log
    tools/quick-gate.sh            # the fast loop: the above, plus a rendering
                                   # gate over the chapters a change reaches
    tools/quick-gate.sh --full     # the whole corpus, pixels with --no-cache

The pixel gate is the release gate. A release is blocked by any T2–T4 failure
that is not filed as a named reference defect.

### The loop one works in

A change to the engine makes every block's stamp stale, so the whole corpus is
ninety minutes of vectors and hours of pixels.  That cannot be the loop one
works in, so the loop is split by what each step can *say*:

| step | what it answers | measured |
|---|---|---|
| the five engine crates' tests, built | did a rule break | 2 s |
| `tools/trip-compare.py` | did the error sequence lose ground | ~5 s |
| vectors, one chapter | did the page's nodes move | ~0.1 s a block |
| pixels, one chapter | did the page change | ~2 s a block, and nothing for a block whose drawing did not change |

`tools/quick-gate.sh` runs the first two always, and vectors and pixels over
the chapters `git status` says the change reaches -- crate paths to chapter
names in a small table -- with `--full` for the milestones.  Two properties
keep that honest: a block the loop renders leaves a fresh stamp, so the full
gate afterwards has only the rest to do; and a pixel verdict is keyed by the
drawing's bytes, so the gate re-renders what moved and reuses the rest.

`tools/trip-compare.py` refuses to go below the agreeing prefix it records
(`EXPECT`), so a change that loses a complaint is caught without rendering
anything.
