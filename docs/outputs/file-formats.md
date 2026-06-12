# Output file formats

Every step in this pipeline reads and writes a small number of plain-text
formats. Knowing them makes the whole workflow debuggable: you can open any
intermediate file and understand exactly what's in it.

## Feature table (ASV / OTU table)

The central deliverable. **Rows are features, columns are samples, cells are read
counts.** Tab-separated, with an ID column first.

```tsv
ASV_ID	S01	S02	S03	S04
ASV1	1043	. 980	0	12
ASV2	0	5	221	197
ASV3	88	0	0	0
```

- First column header varies by tool: `ASV_ID` (our DADA2 script), `#OTU ID`
  (vsearch `--otutabout`), `OTU_ID`. Normalise it if you join tables.
- Counts are **integers** (raw reads), not relative abundances — normalise
  downstream, not here.
- For very wide tables (thousands of samples) a **long/tidy** format
  (`feature_id, sample_id, count`) is sometimes emitted instead; it holds the same
  information.

!!! warning "FASTA and table must always agree"
    Every feature ID in the table must have exactly one record in the
    corresponding FASTA, and vice versa. Whenever a step removes sequences
    ([chimera](../pipeline/chimera-filtering.md), [curation](../pipeline/curation/index.md)),
    re-sync both. Mismatches are the most common source of downstream errors.

## Representative sequences (FASTA)

One record per feature; the header ID matches the table's first column.

```text
>ASV1
TACGGAGGGTGCGAGCGTTAATCGGAATTACTGGGCGTAAAGCGCACGCAGGCGGT...
>ASV2
TACGGAGGGTGCAAGCGTTAATCGGAATTACTGGGCGTAAAGGGCGCGTAGGCGGT...
```

- Wrapped at 0 (single line per sequence) via `--fasta_width 0` — easier to grep.
- During denoising/clustering, headers may carry **abundance annotations**
  (`>ASV1;size=1043`). Strip these (`seqkit replace -p ';.*'`) before building a
  [MUMU match list](../pipeline/curation/mumu.md) so IDs match the table.

## Match list (MUMU input)

Three tab-separated columns: `query`, `target`, `percent_identity`. Produced by
`vsearch --usearch_global … --userfields query+target+id`.

```tsv
ASV7	ASV1	98.4
ASV12	ASV1	96.1
ASV33	ASV2	97.7
```

Only pairs above the build-time `--id` appear. See
[MUMU](../pipeline/curation/mumu.md#build-the-match-list).

## Taxonomy table

One lineage per feature, ideally with per-rank confidence.

```tsv
feature_id	kingdom	phylum	class	order	family	genus	species	confidence	method
ASV1	Animalia	Arthropoda	Insecta	Diptera	Chironomidae	Chironomus	Chironomus_riparius	0.97	blast-lca
ASV2	Animalia	Arthropoda	Insecta	Ephemeroptera	Baetidae	Baetis	NA	0.81	blast-lca
```

- Unresolved ranks are `NA` (not blank) so columns stay aligned.
- `confidence` semantics depend on `method`: SINTAX bootstrap, BLAST identity, or
  LCA support. Always record which.

## metaMATE results (`_results.csv`)

One row per **threshold set** tested, scored against control sequences. You read
this to pick a filtering index for `dump`.

```csv
resultindex,term,threshold,accuracy,precision,recall,asvs_retained,asvs_rejected,...
1,total|n,2,0.91,0.88,0.95,412,38,...
15,library|clade|p,0.01,0.94,0.96,389,61,...
```

See [metaMATE](../pipeline/curation/metamate.md#read-the-results).

## Read-tracking ledger

A table of how many reads survived each step, per sample — your audit trail and
the first thing to inspect when something looks off.

```tsv
sample	input	filtered	denoisedF	denoisedR	merged	nonchim
S01	51230	48910	48455	48201	46880	45990
S02	49880	47220	46990	46710	45110	44380
```

A sudden drop in one column localises the problem (e.g. a cliff at `merged` ⇒
truncation too aggressive; at `nonchim` ⇒ excess chimeras).

## Logs

Each tool writes a per-step log (`*.cutadapt.log`, `merge.log`, `mumu.log`, …).
Keep them — they're the provenance of the run.
[MultiQC](https://multiqc.info/) aggregates cutadapt, FastQC and others into one
HTML report:

```bash
multiqc -o results/multiqc results/
```

## A note on compression

Keep large FASTQ intermediates **gzipped** (`.fastq.gz`); all tools here read gzip
transparently. Final tables and FASTA are small and best left plain-text for easy
inspection and version control.

---

See how these files are organised on disk →
[Directory structure](directory-structure.md).
