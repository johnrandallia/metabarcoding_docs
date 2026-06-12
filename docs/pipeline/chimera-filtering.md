<span class="step-pill">STEP 6</span>

# Chimera filtering

## What & why

A **chimera** is a PCR artefact: an incompletely extended product from one
template anneals to a different template in a later cycle, producing a single
sequence whose 5′ half is organism A and 3′ half is organism B. Chimeras look
like novel taxa and can make up a meaningful fraction of raw amplicons. Removing
them is essential before you interpret diversity.

Two complementary strategies:

- **De novo** — no database needed. A sequence is flagged if it can be explained
  as a combination of two more-abundant sequences in the same dataset (its
  "parents"). This is why abundance annotations matter.
- **Reference-based** — flags sequences that match a chimera of two database
  references. Catches chimeras whose parents aren't both present in your data, but
  depends on a trustworthy, chimera-free reference.

!!! info "Already done?"
    - **DADA2 path:** `removeBimeraDenovo` already performed de novo removal
      inside the [DADA2 script](denoising/dada2.md). Run this page only if you
      *also* want a reference-based pass.
    - **UNOISE3 path:** `uchime3_denovo` already ran inline in the
      [UNOISE3 script](denoising/unoise3.md). Same note applies.

    This page is the standalone reference and the place to add reference-based
    detection.

## De novo (vsearch)

Use `uchime3_denovo` for UNOISE/abundance-annotated data (it expects `;size=`
annotations), or `uchime_denovo` for plain de novo detection.

```bash
mkdir -p 05_nonchimeric
vsearch --uchime3_denovo 04_denoised/ASVs.fasta \
  --sizein --fasta_width 0 \
  --nonchimeras 05_nonchimeric/ASVs.fasta \
  --chimeras    05_nonchimeric/chimeras.fasta \
  --uchimeout   05_nonchimeric/uchime.tsv
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `--uchime3_denovo` | de novo detection tuned for denoised data | for UNOISE/size-annotated input |
| `--uchime_denovo` | classic de novo detection | when sequences lack `;size=` |
| `--abskew` | min abundance ratio parent:chimera | `16` (uchime3 default) / `2` (uchime_denovo) |
| `--sizein` | read `;size=` abundance annotations | required for uchime3 |

## Reference-based (vsearch)

Run *after* de novo, against a curated reference for your marker (e.g. a
chimera-free COI or UNITE/SILVA reference):

```bash
vsearch --uchime_ref 05_nonchimeric/ASVs.fasta \
  --db references/marker_refs.fasta \
  --nonchimeras 05_nonchimeric/ASVs.refclean.fasta \
  --uchimeout   05_nonchimeric/uchime_ref.tsv \
  --threads 4 --fasta_width 0
mv 05_nonchimeric/ASVs.refclean.fasta 05_nonchimeric/ASVs.fasta
```

| Flag | Meaning |
| ---- | ------- |
| `--db` | trusted, chimera-free reference FASTA |
| `--uchimeout` | tab-separated per-sequence chimera scores |

!!! warning "Reference quality is everything"
    Reference-based detection inherits the database's flaws. A reference that
    itself contains chimeras or is incomplete will both miss real chimeras and
    flag genuine novel sequences. Use a curated, marker-appropriate database, and
    treat reference-based removal as a *supplement* to de novo, not a replacement.

## Keep the ASV table in sync

Chimera removal drops sequences from the FASTA — you must drop the same rows from
the ASV table so the two stay consistent:

```bash
# keep only table rows whose ASV ID survived in the FASTA
grep '^>' 05_nonchimeric/ASVs.fasta | sed 's/^>//; s/;.*//' > 05_nonchimeric/keep.ids
( head -1 04_denoised/ASV_table.tsv
  grep -Fwf 05_nonchimeric/keep.ids 04_denoised/ASV_table.tsv
) > 05_nonchimeric/ASV_table.tsv
```

## Output

```
05_nonchimeric/
├── ASVs.fasta           chimera-free sequences
├── ASV_table.tsv        table filtered to surviving ASVs
├── chimeras.fasta       removed sequences (keep for auditing)
└── uchime*.tsv          per-sequence chimera scores
```

## Quality checks

```bash
echo "before: $(grep -c '^>' 04_denoised/ASVs.fasta)"
echo "after:  $(grep -c '^>' 05_nonchimeric/ASVs.fasta)"
```

- [x] Chimeras are usually a **modest fraction** of ASVs (often <10–20% of ASVs,
      far less of reads). A very high rate suggests a problem upstream — most
      often **primers not removed**, which wrecks de novo detection.
- [x] The number of **reads** removed should be small even if the number of ASVs
      removed isn't — chimeras are typically low-abundance.

## Pitfalls

??? danger "Running de novo on data that still has primers"
    Primer sequences anchor false "breakpoints" and inflate chimera calls. Always
    [remove primers](primer-removal.md) first.

??? danger "FASTA and table drifting out of sync"
    Every step that removes sequences must also remove those rows from the count
    table. Re-sync immediately (snippet above) or downstream tools will choke or
    silently mislabel.

??? danger "Reference-based only, no de novo"
    Reference-based detection can't catch chimeras formed from two sequences both
    present in your sample but absent from the database. Always do de novo too.

---

Next → [7 · Clustering](clustering.md) (optional, for OTUs) or
[8 · Curation](curation/index.md).
