# prelum-meta

Project-level home for Prelum: the design, acceptance and handoff
documentation, and the lockfile for the third-party reference sources that
the oracle tests and the visual gates read.

The engine's code lives in the workspace repository
[typographia/prelum](https://github.com/typographia/prelum), one git
submodule per crate.  This repository is the project around it.

```
docs/                   architecture, acceptance, licensing, roadmap, handoffs
refs.lock               the reference checkouts, one path + URL + commit each
scripts/fetch-refs.sh   recreate refs/ from refs.lock
```

## Reference sources

`refs/` is 2.6 GB of third-party source (the TeX Live tree, pdfTeX and
XeTeX, pgf, Tectonic, dvisvgm, MathJax, ...) and is not versioned here.
Place the workspace and its references side by side:

```sh
git clone --recurse-submodules https://github.com/typographia/prelum.git
git clone https://github.com/typographia/prelum-meta.git
cd prelum-meta
scripts/fetch-refs.sh ../refs
```

The crates look for the tree at `../refs` relative to the workspace root
(`CARGO_MANIFEST_DIR/../../../refs`).  Tests that need a reference font or
pattern skip when it is absent, so the workspace builds without `refs/`;
the gates and the oracle tests need it.

Every checkout is pinned in `refs.lock`; `git -C refs/... rev-parse HEAD`
reports what a checkout is at, and `refs.lock` records what it should be.
The references are third-party code under their own licences, listed in
`docs/03-licensing.md`; nothing from them is linked into the engine.

## Repositories

- [typographia/prelum](https://github.com/typographia/prelum): the workspace,
  every crate as a submodule, plus `spec/`, `migration/` and `tools/`.
- The crate repositories, `prelum-*`, `micro-gs` and `web2rust`.
- [coreseekdev/prelum](https://github.com/coreseekdev/prelum): the original
  monorepo, kept as the history of the engine.

Licensed under MIT OR Apache-2.0.
