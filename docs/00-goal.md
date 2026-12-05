# 00 — Goal and scope

## The one-sentence goal

Execute real LaTeX (and therefore real TikZ) and emit **SVG**, with an engine
that can be embedded, run twice in one process, and re-render incrementally.
DVI/XDV is a supported second target from day one; PDF follows.

## In scope

| Area | Decision |
|---|---|
| Engine semantics | TeX82 + e-TeX + the pdfTeX and XeTeX primitive sets |
| Input | 8-bit (pdfTeX personality) and UTF-8/UTF-16 (XeTeX personality) |
| Fonts | **OpenType/TrueType outlines only.** TFM is read for `pdftex`-personality *metrics*; Type1, PK and METAFONT are dropped (spec §5.2) |
| Output | **SVG** (product), **DVI/XDV** (supported target: debugging and the `dvipdfmx` pipeline), **PDF** (deferred, see below) |
| Compatibility | Format files dumped by Prelum itself from `latex.ltx` |
| Incrementality | Paragraph-level memoisation + content-addressed assets |
| Platform | native, wasm32, no globals, multiple instances per process |

## Out of scope (deliberately)

| Area | Why |
|---|---|
| **LuaTeX personality** | `directlua`, `luatexja` and `luacode` are dropped. `unicode-math` is *not* lost: it works on XeTeX through the OpenType MATH table. |
| **PostScript interpreter** | EPS input is a build-time conversion (`epstopdf`), not an engine feature. `pstricks` is dropped. |
| **BibTeX `.bst` / Perl Biber** | `.bst` is a PostScript-like stack language and Biber is Perl. Citations are instead a native engine over `.bib`/CSL (spec §12): no subprocess, no Perl. |
| **PDF-only features** | Outlines, annotations, forms, incremental PDF updates. |
| **Being called TeX** | Knuth's licence requires a changed system not to use the name. Hence *Prelum*. |

## Deferred, not excluded

| Area | Status |
|---|---|
| **PDF output** | Wanted, eventually. The scene IR is device-neutral, the outlines are already retained, and `pdfsavepos` is answered from our own page list — so `scene → PDF` is additive, not a redesign. It lands *after* C3: a PDF writer built before the layout is right just moves the bugs somewhere less visible. |
| **DVI/XDV as a distribution format** | Supported **now** as an output target (`-T dvi`). Two reasons, both practical: it is the most inspectable artefact the engine can produce, and it is the only byte-comparable contract with `pdftex`. It remains not the product path — colour, images, links and Unicode identity degrade to `\special`s. |

The two targets attach to **different IRs**: DVI serialises the page's box list
(because byte parity needs TeX's exact op sequence), SVG serialises the resolved
scene. See `docs/01-architecture.md`.

## Why SVG is the product target

1. **Determinism.** SVG has no `/ID`, no `/CreationDate`, no object-numbering
   order. The same input yields the same bytes, which is what makes
   content-addressed incremental rendering possible.
2. **Text stays text by default.** The default SVG carries `<text>` plus an
   embedded woff2 subset, so output is selectable, searchable and accessible;
   `--outlines` switches to paths for print and for the pixel gates. Embedding
   respects the font's `OS/2.fsType` bits, so a restricted font degrades to
   outlines rather than to a licence violation.
3. **The page model stays ours.** `pdfsavepos` becomes a coordinate query
   against our own page list, not a round-trip through a PDF backend. TikZ's
   `remember picture` / `overlay` therefore work *more* reliably than on pdfTeX.
4. **One target layer.** Every device quirk (y-down, clip, opacity groups) is
   resolved once, instead of being re-derived per backend.

## What success looks like

- `prelum` renders the pgf test suite and a 200-figure TikZ corpus to SVG that
  matches `xelatex` + `dvisvgm` (see 02-acceptance).
- Editing one paragraph of a 200-page document re-renders in well under the
  cost of a full run, with byte-identical output for untouched pages.
- The engine is a library: `Engine::new()` twice in one process, no globals.
- `prelum -T dvi` produces DVI that `dvipdfmx` accepts, and that is
  byte-identical to `pdftex` for the corpus in `docs/02-acceptance.md`.

## Non-goals that people will ask about

- **Not a drop-in `pdflatex` replacement.** It emits SVG. Wrappers can convert.
- **Not a new macro language.** The input language is LaTeX; the new part is
  the engine and the pipeline, not the syntax.
- **Not a Typst competitor.** Typst is a reference for incrementality, not a
  format we consume.
