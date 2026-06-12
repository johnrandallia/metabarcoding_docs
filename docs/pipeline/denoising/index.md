<span class="step-pill">STEP 5 · FORK</span>

# Denoising — choose your tool

**Denoising** infers the set of *true biological sequences* (ASVs / zOTUs) from
noisy reads and counts how many reads support each one in each sample. This is the
heart of the pipeline and the **first of two documented forks**.

Both tools produce the same kind of output — a **FASTA of denoised sequences**
and a **sequence-by-sample count table** — and feed identically into
[chimera filtering](../chimera-filtering.md) and everything downstream. You can
switch between them without changing the rest of your workflow.

<div class="grid cards" markdown>

-   :material-chart-bell-curve:{ .lg .middle } __DADA2__

    ---

    Learns a **per-run, per-quality-score error model** from your data and uses
    it to resolve variants down to a single nucleotide. The most widely used and
    cited denoiser; excellent accuracy.

    **Best for:** most studies, especially when accuracy matters more than speed,
    and when you have well-behaved Illumina runs.

    [:octicons-arrow-right-24: DADA2 walkthrough](dada2.md)

-   :material-flash:{ .lg .middle } __UNOISE3__

    ---

    A fast **heuristic** model (error expectation as a function of abundance and
    distance) implemented in **vsearch**. Operates on merged, dereplicated reads.

    **Best for:** very large datasets, quick iterations, and pipelines already
    built around vsearch. Folds chimera removal into the same step.

    [:octicons-arrow-right-24: UNOISE3 walkthrough](unoise3.md)

</div>

## How they differ

| | **DADA2** | **UNOISE3** (vsearch) |
| --- | --- | --- |
| Error model | Learned from data, per run, per quality score | Fixed heuristic (`alpha`, abundance, distance) |
| Operates on | Unmerged R1/R2 (quality-aware) | Merged, dereplicated reads |
| Output unit | ASV | zOTU (≡ ASV) |
| Speed | Slower; scales with #reads & runs | Very fast |
| Memory | Moderate–high | Low |
| Resolution | Single-nucleotide | Single-nucleotide (≈; `alpha` controls aggressiveness) |
| Chimera step | Separate (`removeBimeraDenovo`) | Built into `--cluster_unoise`, plus a separate pass |
| Language | R (Bioconductor) | C (CLI) |
| Reproducibility quirk | Error model depends on the run's reads | Deterministic given inputs |

## Decision guide

```mermaid
flowchart TD
    A{Marker & goal} --> B{Dataset size}
    B -->|small–medium| C[DADA2<br/>best accuracy]
    B -->|very large / many runs| D{Speed critical?}
    D -->|yes| E[UNOISE3]
    D -->|no| C
    A -->|already vsearch-based pipeline| E
    A -->|need per-run error modelling| C
```

!!! tip "You can run both and compare"
    Because both produce a FASTA + count table, running both on the same input
    and comparing ASV counts, mock-community recovery, and read retention is a
    great sanity check. The [test dataset](../../testing/test-data.md) is small
    enough to do this in seconds.

## What feeds in / what comes out

**In:** primer-free reads. (DADA2: quality-filtered *unmerged* reads; UNOISE3:
*merged, filtered, dereplicated* reads.)

**Out, from either tool:**

```
04_denoised/
├── ASVs.fasta          one record per denoised sequence (ASV / zOTU)
└── ASV_table.tsv       rows = ASV IDs, cols = samples, cells = read counts
```

These two files are the universal hand-off to
[chimera filtering](../chimera-filtering.md), then optional
[clustering](../clustering.md) and [curation](../curation/index.md).

---

Pick one → [DADA2](dada2.md) · [UNOISE3](unoise3.md).
