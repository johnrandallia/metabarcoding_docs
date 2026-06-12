# Metabarcoding Pipeline Docs

A modular, user-friendly documentation site for amplicon **metabarcoding** —
taking you from raw sequencing reads all the way to curated **ASVs** and **OTUs**.

The pipeline is deliberately modular. At each decision point you pick the tool
that fits your marker and study design:

| Step              | Option A            | Option B              |
| ----------------- | ------------------- | --------------------- |
| Denoising         | **DADA2**           | **UNOISE3** (vsearch) |
| Post-clustering   | **MUMU** (LULU)     | **metaMATE** (COI)    |

Built with [Material for MkDocs](https://squidfunk.github.io/mkdocs-material/)
and installable with one command via [pixi](https://pixi.sh).

## Quick start

```bash
# 1. Install pixi (https://pixi.sh) if you don't have it
curl -fsSL https://pixi.sh/install.sh | bash      # Linux / macOS
# or:  iwr -useb https://pixi.sh/install.ps1 | iex # Windows PowerShell

# 2. Preview the docs locally
pixi run docs            # serves at http://127.0.0.1:8000

# 3. Build the static site
pixi run docs-build      # outputs to ./site
```

To set up the bioinformatics toolchain instead:

```bash
pixi shell -e pipeline   # drops you into a shell with DADA2, vsearch, mumu, …
```

## Repository layout

```
metabarcoding_docs/
├── mkdocs.yml          # site configuration & navigation
├── pixi.toml           # reproducible environments (docs + pipeline)
├── docs/               # all documentation content (Markdown)
│   ├── getting-started/
│   ├── pipeline/
│   ├── outputs/
│   ├── testing/
│   └── reference/
└── tests/              # tiny dataset + smoke test
```

## Contributing

Edit the Markdown under `docs/`, preview with `pixi run docs`, and open a PR.
The build runs in `--strict` mode, so broken links and references fail CI.

Licensed under the [MIT License](LICENSE).
