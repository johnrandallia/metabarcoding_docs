# FAQ & troubleshooting

Common questions and the failure modes you're most likely to hit.

## Choosing tools

??? question "ASVs or OTUs — which should I report?"
    Default to **ASVs**: maximum resolution, reproducible across studies, no
    arbitrary threshold. Add a [clustering](../pipeline/clustering.md) step to also
    report **OTUs** when your marker has high intragenomic variation or you need
    continuity with historical 97%-OTU datasets. You can produce both from the
    same denoised data. Full discussion:
    [ASVs vs OTUs](../getting-started/core-concepts.md#asvs-vs-otus).

??? question "DADA2 or UNOISE3?"
    **DADA2** for best accuracy and per-run error modelling (the common default).
    **UNOISE3** when speed matters on very large datasets or you're already
    vsearch-based. They produce interchangeable outputs — try both on the
    [test data](../testing/test-data.md). See the
    [denoising fork](../pipeline/denoising/index.md).

??? question "MUMU or metaMATE?"
    Different jobs. **MUMU** merges abundance/co-occurrence error satellites and
    works on **any** marker. **metaMATE** removes NUMTs/pseudogenes from **coding**
    markers (COI) using the reading frame. For COI, run **metaMATE then MUMU**.
    See the [curation fork](../pipeline/curation/index.md).

??? question "Why MUMU instead of LULU?"
    MUMU is a faster C++ reimplementation that fixes a LULU merging bug and runs as
    a single binary [pixi installs for you](../getting-started/installation.md).
    Use `--legacy` for exact LULU equivalence. See
    [MUMU](../pipeline/curation/mumu.md).

## Installation

??? failure "`pixi: command not found`"
    Open a new terminal after install, or
    `export PATH="$HOME/.pixi/bin:$PATH"`. See
    [Installation](../getting-started/installation.md#troubleshooting).

??? failure "The pipeline tools won't install on Windows"
    The bioinformatics packages target Linux/macOS. Use
    [WSL2](https://learn.microsoft.com/windows/wsl/install) and install pixi inside
    it. The docs site builds fine on native Windows.

??? failure "DADA2 / bioconductor solve is slow or fails"
    DADA2 pulls a large R dependency tree. Ensure both `bioconda` and
    `conda-forge` channels are present (they are in `pixi.toml`), and let the first
    solve finish — it's cached afterwards.

## Pipeline problems

??? failure "Almost no read pairs merge"
    Over-truncation in [quality filtering](../pipeline/quality-filtering.md): your
    `truncLen` values leave too little overlap. Ensure
    `truncLen_R1 + truncLen_R2 ≥ amplicon_length + 12`. Or the amplicon is simply
    longer than `2 × read_length − overlap` — treat as single-end or concatenate.

??? failure "cutadapt keeps only ~half my reads"
    Mixed read orientation. Add `--revcomp`, or run cutadapt once per orientation
    and concatenate. See
    [Primer removal pitfalls](../pipeline/primer-removal.md#pitfalls).

??? failure "An enormous number of chimeras is reported"
    Almost always **primers not removed** before denoising — they create false
    breakpoints. Confirm [primer removal](../pipeline/primer-removal.md) actually
    ran and worked (check retention in the logs).

??? failure "MUMU merges nothing"
    Usually an ID mismatch: the match-list IDs (from the FASTA) don't equal the
    table's first column, often because `;size=` annotations weren't stripped, or
    `--minimum_match` exceeds the match-list `--id`. See
    [MUMU pitfalls](../pipeline/curation/mumu.md#pitfalls).

??? failure "metaMATE flags my authentic sequences as non-authentic"
    Wrong `-s` (genetic code) or `--expectedlength`, so the stop-codon/frame check
    misfires. Verify the NCBI translation table for your taxon and check your
    actual ASV length distribution. See
    [metaMATE pitfalls](../pipeline/curation/metamate.md#pitfalls).

??? failure "My FASTA and count table have different features"
    A step that removed sequences (chimera, curation) didn't update the table — or
    vice versa. Re-sync immediately; this is the most common downstream error. The
    [smoke test](../testing/test-data.md) asserts this invariant.

## Interpretation

??? question "A large fraction of features are unassigned at species level"
    Expected for short metabarcodes and gappy references. Report confidence,
    collapse to the rank your marker can resolve, and treat the unassigned fraction
    as information (novelty / reference gaps), not failure. See
    [Taxonomy](../pipeline/taxonomy.md#quality-checks).

??? question "How do I know the whole pipeline worked?"
    Your **mock community** members should be recovered with the right names and
    your **blanks** should be near-empty. Include both in every run — they're the
    only empirical validation you have.

??? question "How do I make the analysis reproducible for publication?"
    Pin tool versions (`pixi.toml` + `pixi.lock`), record database versions, and
    keep the commands and logs. See
    [Directory structure](../outputs/directory-structure.md#keeping-runs-reproducible).

## Still stuck?

- Re-read the relevant step page — each has a **Pitfalls** section.
- Check the **read-tracking ledger** to localise where reads were lost.
- Run the [smoke test](../testing/test-data.md) to confirm your install is sound,
  then bisect by running steps one at a time.
