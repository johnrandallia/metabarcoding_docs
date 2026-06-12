<span class="step-pill">STEP 9</span>

# Taxonomy assignment

## What & why

The final step gives each curated feature a **biological name** — a taxonomic
lineage — by comparing its sequence to a reference database. This turns an
anonymous feature table into something you can interpret ecologically.

No classifier is perfect: assignments are only as good as the reference database
and the marker's resolving power. Always report the **method, database (with
version), and confidence**, and treat species-level calls with appropriate
caution.

## Inputs

- Curated `curated.fasta` (from [MUMU](curation/mumu.md) or
  [metaMATE](curation/metamate.md)).
- A reference database for your marker (see [Databases](#reference-databases)).

## Option A — BLAST (alignment-based)

Best when you want explicit alignments, percent identity, and the flexibility of a
custom database.

```bash
mkdir -p 08_taxonomy
# build a BLAST db once from a reference FASTA (with taxids if available)
makeblastdb -in references/coi_refs.fasta -dbtype nucl \
  -parse_seqids -out references/coi_db

blastn -query 07_curated/curated.fasta \
  -db references/coi_db \
  -outfmt '6 qseqid sseqid pident length mismatch evalue bitscore staxids sscinames' \
  -max_target_seqs 10 -perc_identity 80 -evalue 1e-10 \
  -num_threads 4 \
  > 08_taxonomy/blast_hits.tsv
```

Then reduce many hits per feature to a single assignment, typically with a
**lowest-common-ancestor (LCA)** over the top hits within a bitscore margin:

```bash
python scripts/blast_lca.py \
  --hits 08_taxonomy/blast_hits.tsv \
  --top-pct 2 --min-identity 90 \
  --out 08_taxonomy/taxonomy.tsv
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `-perc_identity` | discard weak hits below this identity | `80` (LCA refines later) |
| `-max_target_seqs` | hits to keep per query | `10` (enough for LCA) |
| `-evalue` | significance threshold | `1e-10` |
| `--top-pct` (LCA) | bitscore window for "top hits" | `2`% |
| `--min-identity` (LCA) | minimum identity to assign at all | `90`% |

!!! warning "`-max_target_seqs` is not 'best N hits'"
    BLAST's `-max_target_seqs` truncates the search early; it does **not**
    guarantee the *best* N hits. Keep it generously large (≥10) and do the real
    selection in your LCA step.

## Option B — SINTAX (k-mer, with confidence)

Fast, gives a **bootstrap confidence** per rank, ideal for large datasets. Needs a
SINTAX-formatted reference (taxonomy encoded in the headers).

```bash
vsearch --sintax 07_curated/curated.fasta \
  --db references/coi_sintax.fasta \
  --sintax_cutoff 0.8 \
  --tabbedout 08_taxonomy/sintax.tsv \
  --threads 4
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `--sintax_cutoff` | min bootstrap to keep a rank | `0.8` |
| `--tabbedout` | per-feature ranked assignment with confidences | — |

## Reference databases

| Marker | Database | Notes |
| ------ | -------- | ----- |
| COI | [BOLD](https://www.boldsystems.org/), [MIDORI2](https://www.reference-midori.info/) | MIDORI2 ships SINTAX/DADA2-ready files |
| 16S | [SILVA](https://www.arb-silva.de/), [GTDB](https://gtdb.ecogenomic.org/) | GTDB for prokaryote taxonomy |
| ITS | [UNITE](https://unite.ut.ee/) | fungal species hypotheses |
| 18S | [PR2](https://pr2-database.org/), SILVA | protist/eukaryote |
| 12S | [MitoFish](https://mitofish.aori.u-tokyo.ac.jp/) | fish eDNA |

!!! tip "Pin the database version"
    Record the exact database release (e.g. *UNITE 9.0, 2023-07-18*) in your
    methods and, ideally, in the run's output folder. Taxonomy is not reproducible
    without it.

## Build the final annotated table

Join taxonomy onto the curated feature table to produce the analysis-ready
artefact:

```bash
python scripts/join_taxonomy.py \
  --table 07_curated/curated_table.tsv \
  --taxonomy 08_taxonomy/taxonomy.tsv \
  --fasta 07_curated/curated.fasta \
  --out 08_taxonomy/feature_table.annotated.tsv
```

## Output

```
08_taxonomy/
├── blast_hits.tsv (or sintax.tsv)     raw classifier output
├── taxonomy.tsv                       one lineage per feature + confidence
└── feature_table.annotated.tsv        counts + taxonomy + sequence, joined
```

See [File formats](../outputs/file-formats.md#taxonomy-table) for the exact
columns.

## Quality checks

- [x] What **fraction of features** (and of reads) got a confident assignment at
      each rank? A low rate may mean a marker/database mismatch or many novel taxa.
- [x] Do your **positive controls / mock community** members get the **right**
      names? This is the single best validation of the whole pipeline.
- [x] Are **negative controls** dominated by contaminants you can name and
      exclude? Cross-reference with the [tag-jump](quality-filtering.md#tag-jump-filtering)
      results.
- [x] Inspect features assigned to **unexpected kingdoms** (host, human, plant in
      an animal study) — these are off-target amplification to filter out.

## Pitfalls

??? danger "Over-trusting species-level calls"
    Short metabarcodes often can't separate congeners. Report confidence, collapse
    to genus/family where the marker can't resolve, and never present a
    species list without caveats.

??? danger "Database/marker mismatch"
    Classifying COI against a 16S database yields confident nonsense. Match the
    database to your marker and primer region.

??? danger "Ignoring the unassigned fraction"
    A large unassigned set is information, not failure — it can indicate genuine
    novelty, a gappy reference, or residual artefacts. Report it.

---

You now have a **curated, annotated feature table**. See
[Outputs](../outputs/file-formats.md) for schemas, or revisit the
[pipeline overview](overview.md).
