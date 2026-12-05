# 03 — Licensing and clean-room rules

Prelum is intended to be permissively licensed (MIT OR Apache-2.0). That is only
possible if copyleft references are used as **behaviour**, not as **code**.

## Rules

1. **Permissive references may be adapted.** Typst (Apache-2.0), comemo and
   texres (MIT OR Apache-2.0), tectonic (MIT), retex-zonr (MIT), and retex
   (CC0-1.0, i.e. a public-domain dedication — the most permissive entry in the
   set) can be read, copied and modified with attribution.
2. **Copyleft references are behavioural only.** pdfTeX, pgf/TikZ, dvisvgm,
   TeXmacs: read the *specification* (`tex.web` as documentation, the pgf manual,
   the observed output), never transcribe source into Prelum.
2b. **Unlicensed references are read-only.** RusTeX ships no licence file, so
   default copyright applies: read it for structural ideas, do not copy code,
   do not vendor it.
3. **The Knuth licence applies to `tex.web`.** A modified system must not be
   called TeX; Prelum is not. Reading `tex.web` as documentation is explicitly
   what clean-room reimplementations do (see `refs/engines/retex`).
4. **LaTeX is executed, not copied.** `latex.ltx` and packages are loaded at
   runtime from a TeX Live tree or an embedded archive, exactly as any engine
   does. Prelum ships no LaTeX source.
5. **No GPL code in the binary.** If a GPL component is ever needed (e.g. an
   optional EPS converter), it is an external process, not a linked dependency.
5b. **The translated WEB sources are generated, never committed.** A mechanical
   translation of `tex.web` is a derivative work under Knuth's licence. It is
   produced on demand from the user's own TeX Live into `target/`, used only as
   a test oracle, and never linked into `prelum`. See `docs/06-web2rust.md`.
6. **Fonts are data.** Bundled fonts keep their own licences; the engine's
   licence does not cover them.

## Reference inventory

| Path | Upstream | Licence | Use |
|---|---|---|---|
| refs/engines/texlive-source | TeX-Live/texlive-source | mixed (tex.web: Knuth; pdftex: GPL-2.0; xetex: XeTeX licence) | specification and oracle |
| refs/engines/tectonic | tectonic-typesetting/tectonic | MIT | embedding model, c2rust-transpiled XeTeX |
| refs/engines/texres | leoliu0/texres (formerly ratex) | MIT OR Apache-2.0 | pure-Rust pdfTeX toolchain, font/PDF plumbing |
| refs/engines/retex | severin-lemaignan/retex | CC0-1.0 | clean-room LuaLaTeX structure (LLM-generated) |
| refs/engines/rustex | FlexiFormal/RusTeX | **none** (all rights reserved) | modular engine layout; read-only |
| refs/engines/retex-zonr | zonr/reTeX | MIT | early lexer/expansion structure |
| refs/macros/latex2e | latex3/latex2e | LPPL-1.3c | what the engine must execute |
| refs/macros/pgf | pgf-tikz/pgf | LPPL-1.3c + GPL-2.0 | acceptance target |
| refs/render/dvisvgm | mgieseki/dvisvgm | GPL-3.0 | reference DVI/XDV → SVG |
| refs/render/katex-rs | xu-cheng/katex-rs | MIT OR Apache-2.0 | Rust KaTeX port, command surface |
| refs/render/mathjax | mathjax/MathJax-src | Apache-2.0 | TeX input behaviour (MathJax) |
| refs/render/ratex | erweixin/ratex | MIT | Rust KaTeX port, mclass and layout |
| refs/incremental/typst | typst/typst | Apache-2.0 | query-based incremental compiler |
| refs/incremental/comemo | typst/comemo | MIT OR Apache-2.0 | memoisation crate |
| refs/editor/texmacs | texmacs/texmacs | GPL-3.0 | document tree / box model ideas |

`refs.lock` records the exact commit and the licence file hash for every entry;
it is authoritative if this table drifts.  A `-` in the licence column means
the tree has no single licence file: `texlive-source` is per-component
(`tex.web` Knuth, `pdftex.web` GPL-2.0, `xetex.web` XeTeX licence, each under
its own `texk/` directory) and `rustex` has none at all.

The pin, not the licence hash, is what makes the reference reproducible: a
licence file cannot change without the commit changing.  The hash exists so
that a silently relicensed tree is *noticed* rather than trusted.

## Attribution

If Prelum adapts code from a permissive reference, the file header names the
source file and commit. The `NOTICE` file lists every adapted fragment.
