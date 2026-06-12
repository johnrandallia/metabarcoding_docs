# Installation

We use [**pixi**](https://pixi.sh) for installation because it gives you a
**single, reproducible, lock-filed environment** that contains every tool in the
pipeline — DADA2, vsearch, cutadapt, MUMU, metaMATE, BLAST and more — pinned to
exact versions across Linux, macOS and Windows (WSL2).

No `conda activate` juggling, no "it worked last week", no manual compilation of
MUMU. One file (`pixi.toml`) describes everything; one command builds it.

## 1. Install pixi

=== ":material-linux: Linux / :material-apple: macOS"

    ```bash
    curl -fsSL https://pixi.sh/install.sh | bash
    ```

    Restart your shell (or `source ~/.bashrc`) so `pixi` is on your `PATH`.

=== ":material-microsoft-windows: Windows"

    ```powershell
    iwr -useb https://pixi.sh/install.ps1 | iex
    ```

    The **documentation** builds natively on Windows. The **pipeline tools**
    (DADA2, vsearch, …) are distributed for Linux/macOS — on Windows run them
    inside [WSL2](https://learn.microsoft.com/windows/wsl/install) and install
    pixi there with the Linux command above.

Verify:

```bash
pixi --version
```

## 2. Get the project

```bash
git clone https://github.com/johnrandallia/metabarcoding_docs.git
cd metabarcoding_docs
```

## 3. Install an environment

The project defines several environments in `pixi.toml`. Install only what you
need. The bioinformatics environments are **Linux/macOS only** — on Windows,
[run them in WSL2](#3-install-an-environment).

!!! warning "Why the toolchain is split into three environments"
    Some bioconda packages have incompatible requirements: **DADA2** pins one
    version of R while **metaMATE** pins another, and the two cannot coexist in a
    single environment. So the analysis tools are split into a shared **`core`**
    plus one of **`dada2`** / **`metamate`**. Pick the environment matching the
    [denoiser](../pipeline/denoising/index.md) and
    [curation tool](../pipeline/curation/index.md) you'll use — you rarely need
    more than one at a time.

=== "Pipeline — DADA2 (recommended)"

    The DADA2 analysis path (core tools + DADA2):

    ```bash
    pixi install -e pipeline
    pixi shell -e pipeline
    ```

    Sanity-check:

    ```bash
    cutadapt --version
    vsearch --version
    mumu --version
    Rscript -e 'packageVersion("dada2")'
    ```

=== "UNOISE3 (no R)"

    The vsearch/UNOISE3 path needs only the lightweight `core` tools — no R, so
    it installs fastest:

    ```bash
    pixi install -e unoise
    pixi shell -e unoise
    ```

=== "metaMATE (COI)"

    For NUMT/pseudogene curation of coding markers (core tools + metaMATE):

    ```bash
    pixi install -e metamate
    pixi shell -e metamate
    metamate --help
    ```

=== "Docs"

    To build or preview this website (works on any OS, including native Windows):

    ```bash
    pixi install -e docs
    pixi run docs          # http://127.0.0.1:8000
    ```

## What each environment contains

| Environment | Platforms | Purpose | Key packages |
| ----------- | --------- | ------- | ------------ |
| `docs`      | all (incl. Windows) | Build/serve this site | `mkdocs-material`, `mkdocs-glightbox` |
| `core`*     | Linux | Shared analysis tools | `vsearch`, `cutadapt`, `swarm`, `itsx`, `mumu`, `blast`, `seqkit`, `fastqc`, `multiqc` |
| `pipeline`  | Linux | DADA2 path | `core` + `bioconductor-dada2`, `r-base` |
| `unoise`    | Linux | UNOISE3 path | `core` only (no R) |
| `metamate`  | Linux | COI curation | `core` + `metamate` |

<small>\* `core` is a building block reused by the three analysis environments; you
install one of `pipeline` / `unoise` / `metamate`, not `core` directly.</small>

!!! tip "Why pixi over `conda env create`?"
    Pixi writes a cross-platform **`pixi.lock`** capturing the exact build of
    every package. Anyone who checks out your repo and runs `pixi install` gets
    a byte-for-byte identical toolchain — the single biggest win for
    reproducible metabarcoding. It also keeps the environment *inside* the
    project (`.pixi/`), so different projects never clash.

## Pinning versions for a real study

The shipped `pixi.toml` uses version *ranges* (`>=`) so the docs build anywhere.
For a publication-grade analysis you want exact pins. After your first install,
freeze the resolved versions:

```bash
pixi list -e pipeline          # see exactly what was installed
```

Then replace the ranges in `pixi.toml` with the exact versions, commit both
`pixi.toml` **and** `pixi.lock`, and your analysis is reproducible forever.

## Updating

```bash
pixi update                    # re-solve to newest allowed versions
pixi update vsearch            # update a single package
```

Commit the changed `pixi.lock` so collaborators get the same update.

## Troubleshooting

??? failure "`pixi: command not found` after install"
    The installer adds `~/.pixi/bin` to your `PATH` via your shell profile.
    Open a new terminal, or run `export PATH="$HOME/.pixi/bin:$PATH"`.

??? failure "fish shell: `failed to activate environment … IoError NotFound`"
    The pixi installer configures `PATH` for **bash/zsh**, not **fish**. If you
    add it in fish with the *bash* syntax `export PATH=$HOME/.pixi/bin:$PATH`, you
    silently corrupt `PATH` — fish stores `$PATH` as a space-separated list, so
    the `:$PATH` mangles the system directories and pixi can no longer find the
    helpers it spawns during activation. Add it the **fish** way instead (once,
    persists across sessions):

    ```fish
    fish_add_path $HOME/.pixi/bin
    ```

    Open a new shell and `pixi run …` will work. Never use bash `export …:$PATH`
    in fish.

??? failure "`failed to activate environment` or `Virtual package '__glibc …' does not match` (conda is active)"
    These appear when pixi is run **inside an active Anaconda/Miniconda
    environment** — your prompt shows `(base)`. An active conda env breaks pixi's
    environment activation and hides the system `__glibc` virtual package, so
    installs fail. **Don't run pixi inside conda.** Deactivate it first:

    ```bash
    conda deactivate                              # repeat until (base) is gone
    conda config --set auto_activate_base false   # stop conda auto-activating
    ```

    Open a fresh shell and retry. As a last-resort workaround (if `__glibc` is
    still undetected), tell pixi your glibc version explicitly:

    ```bash
    export CONDA_OVERRIDE_GLIBC=2.39              # use your `ldd --version`
    ```

??? failure "Solve takes a long time / fails on the `bioconductor-dada2` package"
    DADA2 pulls a large R dependency tree. Make sure the `bioconda` and
    `conda-forge` channels are both present (they are in `pixi.toml`). If a
    solve fails, try `pixi install -e pipeline --locked=false` to allow a fresh
    re-solve.

??? failure "I'm on Windows and the pipeline tools won't install"
    The bioinformatics packages target Linux/macOS. Install
    [WSL2](https://learn.microsoft.com/windows/wsl/install), open an Ubuntu
    shell, install pixi there, and run the pipeline inside WSL2. The docs site
    itself builds fine on native Windows.

---

Next: run the whole thing on test data → [Quickstart](quickstart.md).
