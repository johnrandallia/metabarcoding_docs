# Core concepts

A plain-English tour of the ideas the rest of these docs assume. If you've run a
pipeline before, skim the [ASVs vs OTUs](#asvs-vs-otus) section and move on.

## What is metabarcoding?

**Metabarcoding** identifies the organisms present in a bulk sample (soil, water,
gut contents, a Malaise trap…) by sequencing a short, taxonomically informative
**marker gene** amplified from the whole community at once.

The recipe:

1. Extract total DNA from the sample.
2. **PCR-amplify** a marker region with primers that bind conserved flanking
   sites — e.g. **COI** for animals, **ITS** for fungi, **16S** for bacteria,
   **18S** for eukaryotes, **rbcL/trnL** for plants.
3. Sequence the resulting **amplicons** (usually paired-end Illumina).
4. Bioinformatically turn millions of noisy reads into a clean **feature table**:
   which sequences occur, and how often, in each sample.

This pipeline is steps 4 onward.

## Reads, amplicons, and the noise problem

A **read** is one sequenced fragment. Because PCR and sequencing both make
mistakes, the raw reads contain three kinds of noise that we must remove or model:

| Noise source | What it looks like | Removed by |
| ------------ | ------------------ | ---------- |
| **Sequencing error** | 1–2 bp differences from the true sequence | Denoising (DADA2/UNOISE3), quality filtering |
| **PCR chimeras** | A sequence stitched from two real templates | Chimera filtering |
| **PCR/seq artefacts, NUMTs, pseudogenes** | Plausible-looking but non-target sequences | Curation (metaMATE), translation checks |
| **Tag-jumping / cross-talk** | Reads assigned to the wrong sample | Tag-jump filtering |

The whole pipeline is, in essence, a sequence of noise filters arranged so that
each one sees data the previous steps have already cleaned.

## ASVs vs OTUs

This is the central modelling decision in modern metabarcoding.

=== "ASV — Amplicon Sequence Variant"

    An **ASV** (also called a **zOTU** or **ESV**) is an *exact, denoised
    sequence*. Denoising algorithms (DADA2, UNOISE3) statistically separate true
    biological sequences from sequencing error, resolving variants that differ by
    **a single nucleotide**.

    - **Pros:** maximum resolution, reproducible across studies (an ASV is a
      sequence, not a study-specific cluster), no arbitrary similarity threshold.
    - **Cons:** one species can yield several ASVs (intragenomic variants,
      heteroplasmy, NUMTs), which may *over-split* diversity.

=== "OTU — Operational Taxonomic Unit"

    An **OTU** groups sequences that are more than a similarity threshold alike —
    classically **97%** — into a single cluster represented by one centroid.

    - **Pros:** collapses within-species variation, robust to a few residual
      errors, familiar and comparable to decades of literature.
    - **Cons:** the threshold is arbitrary and marker-dependent; clusters are
      study-specific; closely related species can be merged.

!!! question "Which should I use?"
    Use **ASVs** when you want maximum resolution and cross-study comparability
    (the modern default). Add a **clustering** step to produce **OTUs** when your
    marker has high intragenomic variation or you need continuity with older
    97%-OTU datasets. You can produce **both** from the same denoised data — ASVs
    are the input to clustering. See [Clustering](../pipeline/clustering.md).

## Denoising

**Denoising** is the step that infers the set of true biological sequences from
noisy reads, and assigns each read to one of them.

- [**DADA2**](../pipeline/denoising/dada2.md) learns a per-run **error model**
  from the data (how likely each base substitution is at each quality score),
  then uses it to decide whether a rare sequence is a real variant or an error of
  a more abundant one. Operates on quality scores, so it runs **before** read
  merging in our layout.
- [**UNOISE3**](../pipeline/denoising/unoise3.md) uses a simpler, faster
  heuristic model of expected error as a function of abundance and sequence
  distance. Operates on **dereplicated, merged** reads.

Both output a set of denoised sequences and a sequence-by-sample count table.

## Chimeras

During PCR, an incomplete extension product from one template can prime on a
different template, producing a **chimera** — a sequence whose 5′ half belongs to
organism A and 3′ half to organism B. Left in, chimeras masquerade as novel taxa.
We remove them with **de novo** detection (`uchime_denovo`/`uchime3_denovo`) and
optionally **reference-based** detection against a trusted database.

## Curation (post-clustering / post-denoising)

Even after denoising and chimera removal, feature tables contain spurious
features: error variants that survived, intragenomic duplicates, and — for
protein-coding markers like COI — **NUMTs** (nuclear copies of mitochondrial
genes) and **pseudogenes**. **Curation** is a final cleanup that uses
*ecological* and *biological* signal rather than per-read statistics:

- [**MUMU**](../pipeline/curation/mumu.md) (a fast C++ reimplementation of
  **LULU**) merges a low-abundance "daughter" feature into a co-occurring,
  similar "parent" when their **co-occurrence pattern** and **abundance ratio**
  indicate the daughter is an error satellite of the parent. Marker-agnostic.
- [**metaMATE**](../pipeline/curation/metamate.md) targets **coding markers**
  (COI). It flags non-authentic sequences using **reading-frame / stop-codon**
  checks and **reference matching**, then evaluates abundance-threshold filtering
  strategies to remove NUMTs and artefacts while retaining true haplotypes.

These are complementary: MUMU cleans abundance/co-occurrence satellites;
metaMATE specifically targets pseudogenes in coding markers. A COI study often
uses metaMATE; an ITS or 16S study typically uses MUMU.

## Tag-jumping

On patterned-flow-cell Illumina machines, a small fraction of reads get assigned
to the **wrong sample** ("index hopping" / "tag-jumping"). The fix is an
abundance-based filter (UNCROSS2-style): a feature is zeroed in a sample if its
count there is below a small fraction `f` of its total across the run. See
[Quality filtering](../pipeline/quality-filtering.md#tag-jump-filtering).

## The feature table

The pipeline's primary deliverable is a **feature table**: rows are features
(ASVs or OTUs), columns are samples, cells are read counts. Alongside it you get:

- a **FASTA** of the representative sequence for each feature,
- a **taxonomy** table assigning each feature to a lineage,
- per-step logs and read-tracking stats.

How these are laid out is covered in [Outputs](../outputs/file-formats.md).

---

Ready? → [Quickstart](quickstart.md) runs all of this on test data.
