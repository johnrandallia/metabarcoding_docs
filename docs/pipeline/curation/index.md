<span class="step-pill">STEP 8 · FORK</span>

# Curation — choose your tool

Even after denoising and chimera removal, feature tables contain spurious
features: surviving error variants, intragenomic duplicates, and — for
protein-coding markers — **NUMTs** and **pseudogenes**. **Curation** is the final
cleanup, using *ecological* and *biological* signal that per-read statistics can't
see. This is the **second documented fork**.

The two tools solve **different problems** and can even be used together:

<div class="grid cards" markdown>

-   :material-vector-link:{ .lg .middle } __MUMU__ — co-occurrence merging

    ---

    A fast C++ reimplementation of **LULU**. Merges a low-abundance "daughter"
    feature into a similar, co-occurring "parent" when their abundance ratio and
    co-occurrence pattern say the daughter is an error satellite.

    **Marker-agnostic.** Use for 16S, ITS, 18S, plant markers — any dataset.

    [:octicons-arrow-right-24: MUMU walkthrough](mumu.md)

-   :material-dna:{ .lg .middle } __metaMATE__ — NUMT / pseudogene removal

    ---

    Targets **coding markers (COI)**. Flags non-authentic sequences via
    **reading-frame / stop-codon** checks and **reference matching**, then
    evaluates abundance-threshold strategies to strip NUMTs and artefacts while
    keeping true haplotypes.

    **Coding markers only.** Use for COI and other protein-coding loci.

    [:octicons-arrow-right-24: metaMATE walkthrough](metamate.md)

</div>

## They're complementary, not exclusive

| | **MUMU** | **metaMATE** |
| --- | --- | --- |
| Signal used | Co-occurrence + abundance ratio + similarity | Translation (stop codons) + reference match + abundance thresholds |
| Targets | Error satellites, intragenomic variants | NUMTs, pseudogenes, sequencing artefacts |
| Marker | **Any** | **Coding only** (COI, etc.) |
| Action | **Merges** daughters into parents | **Removes** non-authentic ASVs |
| Needs a reference? | No (only a self-match list) | Yes (authentic reference sequences) |
| Output | Smaller table, same/fewer features, merged counts | Filtered table, non-authentic features removed |

## Decision guide

```mermaid
flowchart TD
    A{Marker type} -->|COI / protein-coding| B[metaMATE<br/>removes NUMTs & pseudogenes]
    A -->|rRNA / ITS / plant| C[MUMU<br/>co-occurrence merging]
    B --> D{Still want to merge<br/>error satellites?}
    D -->|yes| E[then MUMU]
    D -->|no| F[done]
    C --> F
```

!!! tip "COI best practice: metaMATE then MUMU"
    For COI you can run **metaMATE first** to remove pseudogenes/NUMTs using the
    reading frame, **then MUMU** to merge any remaining abundance satellites. Each
    addresses a different error class.

## What feeds in / what comes out

**In:** chimera-free `ASVs.fasta` (or `OTUs.fasta`) + matching count table.

**Out:** a **curated count table** (and, for metaMATE, a filtered FASTA). This is
the table you carry into [taxonomy](../taxonomy.md) and analysis.

```
07_curated/
├── curated_table.tsv     curated feature × sample table
├── curated.fasta         surviving representative sequences
└── <tool>.log            what was merged/removed and why
```

---

Pick one → [MUMU](mumu.md) · [metaMATE](metamate.md).
