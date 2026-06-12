---
hide:
  - navigation
  - toc
---

# Metabarcoding, demystified

<p style="font-size:1.05rem; max-width:48rem;">
A <strong>modular, well-documented pipeline</strong> for amplicon metabarcoding —
from raw sequencing reads all the way to curated <strong>ASVs</strong> and
<strong>OTUs</strong>. Pick the tools that fit your marker, follow copy-pasteable
commands, and know exactly what every output file means.
</p>

[Get started in 5 minutes :material-rocket-launch:](getting-started/quickstart.md){ .md-button .md-button--primary }
[See the full pipeline :material-sitemap:](pipeline/overview.md){ .md-button }

---

## Why this exists

Most metabarcoding tutorials are either a wall of undocumented shell commands or
a rigid black-box pipeline. This project aims for the middle: **every step is
explained, every parameter is justified, and every fork in the road is a
documented choice** — not a hidden default.

<div class="grid cards" markdown>

-   :material-puzzle:{ .lg .middle } __Modular by design__

    ---

    Swap **DADA2** for **UNOISE3** at the denoising step, or **MUMU** for
    **metaMATE** at curation — without rewriting the rest of your workflow.

-   :material-book-open-variant:{ .lg .middle } __Actually documented__

    ---

    Each step explains *what* it does, *why* it matters, the *parameters that
    matter*, and *what the output looks like* — with worked examples.

-   :material-package-variant-closed:{ .lg .middle } __One-command install__

    ---

    [pixi](https://pixi.sh) builds a reproducible environment with every tool
    pinned. No conda-env wrangling, no "works on my machine".

-   :material-test-tube:{ .lg .middle } __Verifiable__

    ---

    A bundled tiny dataset and [smoke test](testing/test-data.md) let you confirm
    the whole pipeline runs end-to-end before you touch real data.

</div>

---

## The pipeline at a glance

```mermaid
flowchart TD
    A([Raw reads<br/>FASTQ]) --> B[1 · Primer removal<br/>cutadapt]
    B --> C[2 · Quality filtering]
    C --> D[3 · Read merging<br/>vsearch]
    D --> E{4 · Denoising}
    E -->|ASVs| F1[DADA2]
    E -->|zOTUs| F2[UNOISE3]
    F1 --> G[5 · Chimera filtering]
    F2 --> G
    G --> H{6 · Output type}
    H -->|exact variants| I1([ASV table])
    H -->|97% clusters| I2[7 · Clustering<br/>vsearch / SWARM] --> I3([OTU table])
    I1 --> J{8 · Curation}
    I3 --> J
    J -->|co-occurrence| K1[MUMU]
    J -->|NUMTs / COI| K2[metaMATE]
    K1 --> L([9 · Taxonomy<br/>BLAST])
    K2 --> L
    L --> M([Curated, annotated<br/>feature table])
```

!!! tip "New to metabarcoding?"
    Start with [Core concepts](getting-started/core-concepts.md) for a plain-English
    tour of reads, amplicons, ASVs vs OTUs, and why denoising and curation exist.

---

## Choose your path

<div class="grid cards" markdown>

-   :material-dna:{ .lg .middle } __I have COI / metazoan data__

    ---

    DADA2 → ASVs → **metaMATE** to strip NUMTs and pseudogenes.

    [:octicons-arrow-right-24: metaMATE curation](pipeline/curation/metamate.md)

-   :material-mushroom:{ .lg .middle } __I have fungal ITS data__

    ---

    UNOISE3 or DADA2 → optional ITSx → **MUMU** post-clustering curation.

    [:octicons-arrow-right-24: MUMU curation](pipeline/curation/mumu.md)

-   :material-leaf:{ .lg .middle } __I want classic 97% OTUs__

    ---

    vsearch / SWARM clustering → MUMU curation → taxonomy.

    [:octicons-arrow-right-24: Clustering](pipeline/clustering.md)

-   :material-help-circle:{ .lg .middle } __I'm not sure yet__

    ---

    Read the concepts, then let the pipeline overview guide your choices.

    [:octicons-arrow-right-24: Core concepts](getting-started/core-concepts.md)

</div>
