# 11 — Handoff: the state-model rewrite

This document is the whole brief for one change: giving `micro-gs` a
PostScript graphics state — a pen in user space and a CTM stack — and making
every form carry its content in the frame it was written in.

Read this file top to bottom before touching code.  Every number in it was
measured; every failed variant is listed with its result so it is not tried
again.

---

## 1. Where things stand

| item | value |
|---|---|
| branch / commit | `master`; the state model below is `ae83f17`, and **steps 1-2 are landed** (see §6) |
| vector gate | **2355 / 2355 pass, 0 fail, 0 skip** — every block is decided (see the roadmap's "The vector gate decides every block") |
| pixel gate | **2341 pass, 14 fail, 0 skip** with `resvg` and the three-reader rule; nothing is excused. Every image block is drawn now (`base-images` 4/4) and a pattern is anchored at the page (see the roadmap); the 14 left are seven fadings in `tikz-transparency` (019, 020, 023-027) plus `tutorial-map/007`, four `library-patterns` blocks whose hairline lattice no two rasterisers agree on, `tikz-actions/071` and `library-folding/001` |
| `base-transparency` | **12 / 12 pass, 0 fail** (8 of them `SKIP (reference)`) |
| unit tests | `cargo test --workspace --release` green (24 in `micro-gs`) |

The numbers in this table are what the guards must hold from here on.  What
the landed change had to add to §4 is written up at the end of
`docs/04-roadmap.md` ("The pen lands"): text is measured from `anchor =
frame . pen` taken *before* the picture replaces the frame, not from the
frame's own space, and the pen has to live in the picture's space for that to
mean the pen's place on the page.

The nine chapters this work can break, and the numbers they must hold:

| chapter | pixels (pass / fail / skip) | vectors | why it is a guard |
|---|---|---|---|
| `tutorial-chains` | 1 / 0 / 20 | 21/21 | text: every `\node` label |
| `tikz-shapes` | 119 / 0 / 0 | 119/119 | text under rotation and scaling |
| `base-transparency` | 4 / 0 / 8 | 12/12 | fadings: the mask's space |
| `base-shadings` | 4 / 1 / 9 | 14/14 | page shadings, `shfill` |
| `library-shapes` | 95 / 1 / 0 | 96/96 | shadings fitted to paths (the ball) |
| `pgffor` | 18 / 1 / 1 | 20/20 | `012` is a fitted ball: r must be 22.68bp, centre on its own box |
| `library-patterns` | 8 / 0 / 0 | 8/8 | tiling patterns must not move |
| `base-patterns` | 2 / 2 / 0 | 4/4 | PaintProc tiles |
| `gd-overview` | 5 / 0 / 0 | 5/5 | the format still has the LuaTeX personality |

---

## 2. The 22 pixel failures, by cause

| count | blocks | cause |
|---|---|---|
| 13 | `tikz-transparency/017`–`027`, `033`, `034` | 11 are the checkerboard *behind* a fade (below); 2 are transparency groups |
| 2 | `tikz-actions/071`, `073` | a **rotated** fading's mask cuts its own fill |
| 2 | `base-patterns/003`, `004` | PaintProc tile: the reference's stroke width differs |
| 2 | `pgffor/012`, `library-shapes/085` | a `shfill` fitted to a path, frame origin |
| 1 | `base-shadings/015` | `shfill` fills the clip, not the page |
| 1 | `tikz-design/006` | `shfill` |
| 1 | `tutorial-map/007` | a fading: the same mask-space debt |

`tikz-transparency/017`–`027`: the two reference *pipelines* disagree about
where a tiling pattern starts.  PostScript's `makepattern` maps pattern space to
the **current user space** (the picture); PDF's pattern matrix maps it to the
**default coordinate system of the page**.  Measured on 017: our cell
boundaries at `y = 0.06 + 11.339k`, pdflatex's at `y = 10.30 + 11.339k`.  We
follow dvips/dvisvgm, which the gate treats as the authority wherever it can
draw, so these blocks are only visible where it cannot (a fading) and pdflatex
judges.  **Do not "fix" the tile grid**: anchoring it at the page was tried and
cost `library-patterns` all eight blocks.

---

## 3. The model today

Everything is in `prelum/crates/micro-gs/src/lib.rs`.

```
Interpreter (line ~690)          State (line ~491)
  page: Point                      ctm: Matrix              user -> device
  current: (f64,f64)   device      frame: (f64,f64)         origin @beginspecial
  start: (f64,f64)     device      anchor: (f64,f64)        the pen it opened at
  first: Point         device      reframed: bool           a concat since
  segments: Vec<Segment> device    clip_box / clip_path     the clip in force
  clips: usize                     shade_ctm: Option<Matrix> the `pgfs` frame
  clips_at_paint: usize            mask: Option<u64>
  fading_clip: bool                tiling: Option<Tiling>
  defining / defined               width, colour, dash, join, miter, opacities
```

Key functions, all of which read the four stand-ins above:

| function | line | does |
|---|---|---|
| `@beginspecial` | 1815 | `origin = current + (ctm.e - frame.0, ctm.f - frame.1)`, then `ctm = [1 0 0 -1 origin]` at top level, or the outer linear part nested |
| `@endspecial` | 1856 | restores the snapshot |
| `move_to` | 938 | DVI point -> device (`page`) -> `moveto_device` |
| `moveto`/`lineto`/`curveto` | ~2357 | user coords -> `to_device` -> `to_page` |
| `path_box` | 964 | bbox of `first`/`segments` (device) |
| `paint` | 1340 | records a form's content when `defining` is set; fits a shading to `clip_box` |
| `mask_form` | 865 | `content = p - page`, `matrix = T(page) · placement`, then `centred_shading` |
| `tiling_of` | 1018 | runs the PaintProc at `setpattern` and snapshots the tile |
| `text_place` | 1119 | `(p - page - anchor)` and `[a, b, -c, -d, page + e, page + f]` |
| `text_matrix` | 1155 | `[a, -b, c, -d]` — the picture's flip undone |

The comment on `reframed`/`anchor`/`frame` says it plainly: three different
stand-ins for one PostScript thing.  That is the debt.

---

## 4. The target model

1. **`pen: (f64,f64)` in user space.**  `current` becomes a derived device
   point (`ctm · pen`) used only where a device point is genuinely wanted.
   `currentpoint` returns the pen; `moveto` sets the pen; a `concat` does not
   move it (it moves where it lands).
2. **The CTM stack is the save stack.**  `save`/`restore` and
   `@beginspecial`/`@endspecial` push and pop `State` — they already do; the
   point is that nothing else may *approximate* the frame.
3. **`@beginspecial` composes.**  dvips's `normalscale currentpoint TR`:
   linear part inherited, origin at the pen.  `frame`, `anchor`, `reframed`
   and the `current += shift` arithmetic disappear with it.
4. **A form's content is recorded in the form's frame `F`** (the CTM at
   `/BP`), and placed by `C` (the CTM at `/SP`), so `page = C · F⁻¹ · p`.
5. **A mask carries the ramp only; the page clip carries the shape.**  That is
   what pdflatex's PDF does (`BBox 0 0 100 100`, content = the shading,
   `W n` on the page before the fill).

---

## 5. What was measured (do not repeat these)

Fading/mask work, in order:

| variant | result |
|---|---|
| pen through the CTM, `origin = pen` | `tutorial-chains` 0/21, 15 fail |
| + frame inherits the outer linear part | `tutorial-chains` 0/21, 15 fail |
| + anchor stored in base coordinates | same |
| compose only the linear part, keep the old origin rule | `pgffor` 8/20, 9 fail (ball r correct, centre 27bp/72bp off) |
| `text_place` matrix fix attempt | `text_place` is `[a, b, -c, -d]`, undoing one flip; composing makes it two and mirrors every glyph |

Mask/form work:

| variant | result |
|---|---|
| mask = the fill's own path (ramp box), page clip trims, no centring | `base-transparency` 0 → 2 fail; `tikz-actions` vectors 61/73 → 72/73 |
| content through `placement⁻¹`, radii scaled | `base-transparency` 0 → 5 fail |
| content without the paper shift, matrix without `T(page)` | 0 → 5 fail |
| both removed | 0 → 2 fail |
| PaintProc deferred to fill time | nothing changed anywhere (pgf's proc sets no line width); reverted |

What is **load-bearing today**, each proven by removing it:

| removed | breaks |
|---|---|
| `centred_shading` in `mask_form` | 006, 009 |
| the one-shot fading clip (`fading_clip`) | 010 |
| the degenerate-clip rule at `/SP` | 011 |
| `content = p - page` | 006–009 |
| `matrix = T(page) · C` | 006–009 |
| `mask = None` after a paint | 073's circle gets a stale mask (unit test covers it) |

Not load-bearing but kept for semantics: suppressing a clip that a *form's*
content opens from reaching the page (`clip`, `if self.defining.is_none()`).

### The algebra, exactly (block 006, from a trace)

```
/BP frame F = identity
/SP frame C = [1 0 0 -1 76.712 109.495]
page (DVI origin on the paper) = (72, 72)
content = p - page
mask matrix = M = T(page) · C
M(p - page) lands the ramp box exactly where pdflatex puts it.
```

A form holds two things that live in different spaces — the shape (the clip, at
the use site) and the ramp (drawn in the box's space and moved by `C`).  While
`C`'s linear part is a flip they move together and nothing shows; with a
rotation (`fading angle`, `tikz-actions/073`) the same move turns the shape
against its fill.

---

## 6. The order of work

Each step ends in a build + the guard chapters in §1.  Land a step only when
the guards hold; otherwise revert it whole.

**Step 1 — pen in user space.  Landed in `ae83f17`.**
`pen`/`start` in `State`, in user space *and kept in the picture's space*:
`moveto` converts a program point through `frame⁻¹ · ctm`, `currentpoint`
inverts it, and a path point is `ctm · pen` as the segment is recorded.
`move_to` reads the DVI cursor through `frame`, not `ctm`:
`pen = frame⁻¹ · (cursor - page)`.
Guards: `tutorial-chains`, `tikz-shapes`.

**Step 2 — `@beginspecial` composes; `frame`, `reframed` and the device
anchor are gone.  Landed in `ae83f17`.**
`ctm = [outer.a, outer.b, outer.c, outer.d, landing]` with
`landing = ctm · pen`: the linear part is **inherited**, not re-flipped (the
brief's `-outer.c, -outer.d` is the variant §5 measured failing), because
dvips's two negated scales cancel.  The pen then sits at (0, 0) in the new
frame.  `frame` means "the frame the cursor is read in"; `anchor` is the pen's
place on the page at that moment, and text is measured from it with
`[a, b, -c, -d]` kept.  The brief's `text_place = (pen, [a, b, c, d, ...])`
loses the frame's scale: 24 blocks fail the pixel gate and
`base-scopes/008` fails the vector gate by 4.9bp.
Guards: `tutorial-chains`, `tikz-shapes`, `base-transparency`, `pgffor`.

**Step 3 — form content in `F`.**
In `paint`'s form branch, record points as `F⁻¹(p)` using the frame stored in
`defining`; the placement becomes `C`.  `mask_form` then has nothing left to
do but the ramp's centring and the radii.
Guards: `base-transparency` 12/12, `tikz-actions` 0 fail, `pgffor/012`
(r = 22.68bp, centre on its box).

**Step 4 — the mask carries the ramp only.**
Drop the clip-as-shape substitution; let the page clip trim, and keep the clip
standing for the whole fade (pgf clips once per use, `pgfsmaskinplace`).
Guards: `base-transparency`, `tikz-actions`, `tikz-transparency/017`
(its residual is the tile grid, which must not get worse).

**Step 5 — the tile grid**, if and when the gate can tell "the references
disagree" apart from "we are wrong" (see §2).  Not part of this change.

---

## 7. Pitfalls, all hit at least once

* **Memory.** Every `cargo build`/`cargo test`/gate run goes through
  `systemd-run --user --scope -q -p MemoryMax=3G`.  An unconstrained
  `cargo test --workspace` has taken the desktop session down before.
* **The cargo cache lies.** `cargo clean -p` can leave a fingerprint that makes
  the next build say `Finished` in 0.05s without relinking.  If behaviour does
  not match the source, `rm -f target/release/prelum` and rebuild; check the
  mtime and the size (a Lua build is ~4.51MB, one without `lua` ~3.86MB).
* **`cargo test --workspace --release` replaces the CLI** with a build that has
  no `lua` feature, *and* `ensure_format` may rebuild `latex.fmt` with it.  Then
  every `gd-*` block reports "You need to run LuaTeX" and the vector gate says
  `2203/2355, 142 fail`.  Fix: rebuild with `--features lua`, `rm -f
  target/latex.fmt`, let `ensure_format` rebuild, and check `--chapter
  gd-overview` is 5/5 before believing any number.
* **A classification round is not a result.** `cargo clean` also deletes
  `target/vectors/*/.corpus-fail`, the gate's `lua`/`pdf`/`none` markers.  The
  next full run re-classifies and prints `NEEDS (lua)`; `grep -c "NEEDS (lua)"`
  non-zero means the numbers do not count.
* **Do not touch `target/release/prelum` or `target/vectors` while a gate
  runs** — an earlier session deleted the binary mid-run and wasted two hours.

### Commands

```sh
cd /home/nzinfo/src.tex/prelum
systemd-run --user --scope -q -p MemoryMax=3G bash -c \
  'cd /home/nzinfo/src.tex/prelum && cargo build --release -p prelum-cli --features lua'
systemd-run --user --scope -q -p MemoryMax=3G python3 -c \
  "import importlib.util,pathlib
spec=importlib.util.spec_from_file_location('c','tools/pgf-compare.py')
c=importlib.util.module_from_spec(spec); spec.loader.exec_module(c)
c.ensure_format(pathlib.Path('target/latex.fmt').resolve())"

cd /home/nzinfo/src.tex
systemd-run --user --scope -q -p MemoryMax=3G python3 prelum/tools/pgf-vectors.py \
  /home/nzinfo/src.tex/.tmp/corpus --chapter tutorial-chains
systemd-run --user --scope -q -p MemoryMax=3G python3 prelum/tools/pgf-pixels.py \
  /home/nzinfo/src.tex/.tmp/corpus --chapter tutorial-chains --no-cache
```

A full double gate is `pgf-vectors.py <corpus>` (≈45 min) then
`pgf-pixels.py <corpus>` (≈45 min); run them in one background command so
nothing touches the artefacts in between.

---

## 8. How to judge a step

A step is done when, on the same corpus and the same judges:

* the three guards in §1 for that step hold at their current numbers, **and**
* the pixel total is not worse: **2208 pass / 22 fail / 125 skip**, and
* `grep -c "NEEDS (lua)"` on the vector log is 0, **and**
* `cargo test --workspace --release` is green.

A step that moves a failure from one chapter to another is a failure, not
progress: that is what every one of the eleven variants in §5 did.

---

## 9. What not to do

* Do not re-try a variant from §5.  Each has a number attached.
* Do not "fix" the tile grid (see §2).
* Do not patch `mask_form` alone; the two spaces are not related by the
  placement, which is why every patch there either does nothing or costs
  `base-transparency`.
* Do not add a fallback or a special case for one block.  Every block in §2 has
  a cause, and the causes are two: the frame debt (§6) and the reference
  disagreement (§2).
