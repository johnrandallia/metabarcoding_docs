# Pipeline overview

This pipeline takes **demultiplexed paired-end FASTQ** files and produces a
**curated, taxonomically annotated feature table** (ASVs and/or OTUs). It is
organised as a sequence of well-defined steps, with **two documented forks**
where you choose the tool that fits your data.

## The full flow

```mermaid
flowchart TD
    A([Raw demultiplexed reads<br/>1 pair per sample]) --> B[<b>1 · Primer removal</b><br/>cutadapt]
    B --> C[<b>2 · Quality filtering</b><br/>+ tag-jump filtering]
    C --> D[<b>3 · Read merging</b><br/>vsearch]
    D --> E{<b>4 · Denoising</b>}
    E -->|DADA2| F1[ASVs]
    E -->|UNOISE3| F2[zOTUs]
    F1 --> G[<b>5 · Chimera filtering</b><br/>vsearch uchime]
    F2 --> G
    G --> H{Need 97% OTUs?}
    H -->|no| K{<b>7 · Curation</b>}
    H -->|yes| J[<b>6 · Clustering</b><br/>vsearch / SWARM] --> K
    K -->|co-occurrence| L1[MUMU]
    K -->|NUMTs / COI| L2[metaMATE]
    L1 --> M[<b>8 · Taxonomy</b><br/>BLAST / SINTAX]
    L2 --> M
    M --> N([Curated, annotated<br/>feature table + FASTA])

    style E fill:#00897b,color:#fff
    style K fill:#00897b,color:#fff
```

## Step-by-step

| # | Step | Default tool | Alternatives | Output |
| - | ---- | ------------ | ------------ | ------ |
| 1 | [Primer removal](primer-removal.md) | cutadapt | — | primer-free FASTQ |
| 2 | [Quality filtering](quality-filtering.md) | DADA2 `filterAndTrim` / vsearch | — | clean FASTQ |
| 3 | [Read merging](read-merging.md) | vsearch `--fastq_mergepairs` | DADA2 `mergePairs` | merged FASTA |
| 4 | **[Denoising](denoising/index.md)** | **DADA2** | **UNOISE3** | ASVs + table |
| 5 | [Chimera filtering](chimera-filtering.md) | vsearch `uchime3_denovo` | reference-based | chimera-free ASVs |
| 6 | [Clustering](clustering.md) *(optional)* | vsearch `cluster_size` | SWARM | OTUs + table |
| 7 | **[Curation](curation/index.md)** | **MUMU** | **metaMATE** | curated table |
| 8 | [Taxonomy](taxonomy.md) | BLAST | SINTAX, IDTAXA | annotated table |

!!! abstract "The two forks, in one sentence each"
    **Denoising** — DADA2 (per-run error model, the most-used default) vs UNOISE3
    (faster heuristic, great for very large datasets). **Curation** — MUMU
    (co-occurrence merging, any marker) vs metaMATE (stop-codon/reference NUMT
    removal, for coding markers like COI).

## Two layouts: DADA2-first vs vsearch-first

The order of *quality filtering*, *merging*, and *denoising* differs slightly
between the two denoisers, because DADA2 needs per-base quality scores while
UNOISE3 works on merged, dereplicated sequences. Both are first-class; the step
pages spell out each path.

=== "DADA2 path"

    ```
    primers → filterAndTrim (per-read QC, on R1/R2 separately)
            → learnErrors + dada (denoise R1 & R2)
            → mergePairs
            → makeSequenceTable + removeBimeraDenovo
            → ASVs
    ```

    Quality filtering and denoising happen on the **unmerged** reads; merging
    comes after denoising. This lets DADA2 model forward and reverse error
    profiles independently.

=== "UNOISE3 path"

    ```
    primers → vsearch --fastq_mergepairs (merge first)
            → vsearch --fastq_filter (quality filter merged reads)
            → vsearch --derep_fulllength
            → vsearch --cluster_unoise (denoise)
            → vsearch --uchime3_denovo
            → zOTUs (ASVs)
    ```

    Reads are **merged first**, then filtered, dereplicated and denoised as full
    amplicons.

## Choosing a path for common markers

| Marker | Typical denoiser | Clustering? | Curation | Notes |
| ------ | ---------------- | ----------- | -------- | ----- |
| **COI** (animals) | DADA2 | optional 97% | **metaMATE** | coding marker → NUMTs are the main problem |
| **ITS** (fungi) | DADA2 or UNOISE3 | optional + ITSx | **MUMU** | variable length → run [ITSx](primer-removal.md#its-extraction-optional) |
| **16S** (bacteria) | DADA2 | optional 97% | MUMU | classic ASV workflow |
| **18S / 12S** | DADA2 | optional | MUMU | — |
| **rbcL / trnL** (plants) | DADA2 or UNOISE3 | optional | MUMU | — |

## Conventions used in these docs

- Commands assume you are inside `pixi shell -e pipeline`.
- Inputs and outputs are named explicitly so steps chain cleanly.
- Every step page follows the same structure: **What & why → Inputs → Command →
  Parameters that matter → Output → Quality checks → Pitfalls**.
- Numbered output directories (`01_trimmed/`, `02_dada2/`, …) keep a run tidy and
  auditable — see [Directory structure](../outputs/directory-structure.md).

---

Start the walkthrough → [1 · Raw data](raw-data.md).
