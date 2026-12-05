# prelum-meta

The project around the engine: the design, acceptance and handoff
documentation, and the pinned third-party reference trees that the oracle
tests and the visual gates read.

The code lives in [typographia/prelum](https://github.com/typographia/prelum),
one git submodule per crate.  Clone this repository as the project root and
the workspace inside it:

```sh
git clone https://github.com/typographia/prelum-meta.git prelum-project
cd prelum-project
git clone --recurse-submodules https://github.com/typographia/prelum.git
tools/refresh-refs.sh                     # refs/ -> the commits in refs.lock
cargo test --workspace --manifest-path prelum/Cargo.toml
```

```
docs/        architecture, acceptance, licensing, roadmap, handoffs
refs.lock    one record per reference: path, URL, commit, licence, sha256
tools/       check-refs.sh (verify), refresh-refs.sh (restore or update)
```

The crates look for the reference tree at `../refs` from the workspace root
(`CARGO_MANIFEST_DIR/../../../refs`); the layout above puts it there.  Tests
that need a reference font or pattern skip when the tree is absent, so the
workspace builds without `refs/`; the gates and the oracle tests need it.

## The reference lock

`refs.lock` records five tab-separated fields per tree: the path under
`refs/`, the upstream URL, the pinned commit, the licence file used for the
hash, and the SHA-256 of that licence file.  The licence columns are how a
pin also pins the terms the tree is read under.

```sh
tools/check-refs.sh             # commit, work-tree cleanliness, licence hash
tools/check-refs.sh --write     # regenerate refs.lock from refs/ on disk
tools/refresh-refs.sh           # restore every tree at its pinned commit
tools/refresh-refs.sh --update  # move every pin to upstream HEAD, relock
```

`check-refs.sh` is read-only and exits non-zero on drift, so it runs in CI.
The tools default to `refs/` and `refs.lock` beside them; `PRELUMS_REFS` and
`PRELUMS_LOCK` point them at another checkout (the workspace CI does this).

The references are third-party code under their own licences, listed in
`docs/03-licensing.md`; nothing from them is linked into the engine.  NOTICE
lists the fragments that were adapted (none yet) and the trees read for
behaviour only.

## Repositories

- [typographia/prelum](https://github.com/typographia/prelum): the workspace,
  every crate as a submodule, plus `spec/`, `migration/` and `tools/`.
- The crate repositories, `prelum-*`, `micro-gs` and `web2rust`.
- [coreseekdev/prelum](https://github.com/coreseekdev/prelum): the original
  monorepo, kept as the history of the engine.

Licensed under MIT OR Apache-2.0.
