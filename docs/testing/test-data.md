# Test data & smoke test

A pipeline you can't test is a pipeline you can't trust. This project ships a
**tiny dataset** and a **smoke test** so you can confirm the whole workflow runs
end-to-end — on your machine, with your installed toolchain — before pointing it
at real data or after changing a parameter.

## What's bundled

```text
tests/
├── data/
│   ├── reads/                  # a handful of paired-end FASTQ samples (small)
│   │   ├── S01_R1.fastq.gz
│   │   ├── S01_R2.fastq.gz
│   │   └── …
│   ├── coi_references.fasta    # authentic refs for metaMATE / taxonomy
│   ├── specifications.txt      # example metaMATE specification
│   └── expected/               # expected outputs to diff against
│       ├── ASV_count.txt       # expected number of ASVs (±tolerance)
│       └── feature_ids.txt
└── run_smoke_test.sh           # the end-to-end test driver
```

The reads are deliberately small (a few thousand pairs across a few samples,
including a **blank** and a **mock** sample) so the whole test finishes in well
under a minute.

## Run it

```bash
pixi run test
# or, inside the environment:
pixi shell -e pipeline
bash tests/run_smoke_test.sh
```

A passing run ends with:

```text
✅ Smoke test passed — 42 ASVs, all expected features present
```

## What it checks

The smoke test runs a fast representative path (synthetic reads → cutadapt →
UNOISE3 denoising → chimera removal → MUMU) and asserts:

- [x] every step produces its expected output file, non-empty;
- [x] the FASTA and the count table have the **same** feature IDs (the sync
      invariant);
- [x] the number of ASVs is within tolerance of the expected value;
- [x] the **mock community** members are recovered and the **blank** is
      (near-)empty;
- [x] read counts are conserved across MUMU merging.

The script **generates a tiny synthetic dataset on the fly** if
`tests/data/reads/` is empty, so it works immediately after a fresh clone with no
large files in the repo. The UNOISE3/vsearch path is used because it is robust on
very small inputs; the [DADA2 path](../pipeline/denoising/dada2.md) exercises the
same plumbing and is what most real studies use.

It's a *smoke* test — it proves the plumbing works and catches regressions
(a broken install, an incompatible tool version, a logic slip), not that your
biological parameters are optimal for *your* data.

## The test driver

`tests/run_smoke_test.sh` is also a **worked, runnable example** of the whole
default pipeline — read it as a compact companion to the
[Quickstart](../getting-started/quickstart.md):

```bash
--8<-- "tests/run_smoke_test.sh"
```

!!! note "The `--8<--` above"
    That's an MkDocs *snippet* include — when the docs build, the live contents of
    `tests/run_smoke_test.sh` are inlined here, so this page can never drift out of
    sync with the actual script.

## Testing your own changes

When you tune a parameter or swap a tool:

1. Run `pixi run test` first to confirm the baseline passes.
2. Make your change.
3. Run it again — a newly failing assertion tells you what your change affected.
4. For tool swaps (e.g. UNOISE3 instead of DADA2), run **both** paths on the test
   data and compare ASV counts and mock recovery side by side.

## Adapting the test for CI

The smoke test returns a non-zero exit code on failure, so it drops straight into
CI:

```yaml
# .github/workflows/test.yml (sketch)
- uses: prefix-dev/setup-pixi@v0.8.1
- run: pixi run test
```

Combine it with `pixi run docs-build` (which runs `mkdocs build --strict`, failing
on any broken link) for a complete CI gate on every push.
