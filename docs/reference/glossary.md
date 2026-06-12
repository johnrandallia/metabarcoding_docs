# Glossary

Plain-English definitions of the terms used throughout these docs.

Amplicon
: The DNA fragment produced by PCR-amplifying a marker region. In metabarcoding,
  one amplicon ≈ one copy of the target locus from one template molecule.

ASV — Amplicon Sequence Variant
: An exact, denoised sequence resolved to single-nucleotide differences. Also
  called a **zOTU** or **ESV**. Contrast with **OTU** (below).
  See [ASVs vs OTUs](../getting-started/core-concepts.md#asvs-vs-otus).

Bimera
: A chimera formed from exactly **two** parent sequences (the common case).
  DADA2's `removeBimeraDenovo` targets these.

Chimera
: A PCR artefact sequence stitched together from two (or more) different template
  molecules. Removed in [chimera filtering](../pipeline/chimera-filtering.md).

Clade
: A group of sequences sharing a common ancestor. metaMATE bins ASVs into clades
  to apply abundance thresholds within phylogenetically coherent groups.

Co-occurrence
: How often two features appear together across samples. MUMU uses it to decide
  whether a rare feature is an error satellite of an abundant, co-occurring one.

Dereplication
: Collapsing identical sequences into one record annotated with its count
  (`;size=N`). A prerequisite for the UNOISE3 path.

Denoising
: Inferring the set of true biological sequences from noisy reads and assigning
  reads to them. Done by [DADA2](../pipeline/denoising/dada2.md) or
  [UNOISE3](../pipeline/denoising/unoise3.md).

Expected errors (EE)
: The sum of per-base error probabilities across a read. The principled basis for
  quality filtering (`maxEE`), better than a single quality cutoff.

Feature table
: The matrix of features (ASVs/OTUs) × samples × counts — the pipeline's primary
  deliverable. See [File formats](../outputs/file-formats.md#feature-table-asv-otu-table).

LCA — Lowest Common Ancestor
: The most specific taxonomic rank shared by a feature's top database hits. Used
  to make a conservative taxonomy call from multiple BLAST hits.

Marker / barcode
: The taxonomically informative gene region amplified — e.g. COI, ITS, 16S, 18S,
  rbcL.

Mock community
: A sample of known composition included in a run to validate the pipeline. Your
  best end-to-end ground truth.

NUMT — Nuclear Mitochondrial DNA
: A copy of a mitochondrial gene that has been inserted into the nuclear genome.
  Co-amplifies with the real mitochondrial marker and masquerades as a distinct
  haplotype. The main target of [metaMATE](../pipeline/curation/metamate.md).

OTU — Operational Taxonomic Unit
: A cluster of sequences grouped by a similarity threshold (classically 97%).
  Contrast with **ASV** (above). See
  [Clustering](../pipeline/clustering.md).

Post-clustering curation
: A cleanup step after denoising/clustering that uses ecological/biological signal
  (co-occurrence, reading frame) to merge or remove spurious features. MUMU and
  metaMATE. See [Curation](../pipeline/curation/index.md).

Pseudogene
: A non-functional gene copy. In coding markers it often carries stop codons or
  indels that break the reading frame — the signal metaMATE exploits.

Read
: One sequenced fragment. Paired-end sequencing produces a forward (R1) and
  reverse (R2) read per template.

Tag-jumping / index hopping
: Mis-assignment of reads to the wrong sample on patterned flow cells. Removed by
  [tag-jump filtering](../pipeline/quality-filtering.md#tag-jump-filtering).

zOTU — zero-radius OTU
: USEARCH/UNOISE3's name for an ASV. Functionally identical to an ASV.
