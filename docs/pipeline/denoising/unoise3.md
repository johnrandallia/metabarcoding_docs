<span class="step-pill">STEP 5 · OPTION B</span>

# Denoising with UNOISE3

[UNOISE3](https://www.drive5.com/usearch/manual/unoise_algo.html) (here via the
open-source [**vsearch**](https://github.com/torognes/vsearch) `--cluster_unoise`)
denoises with a fast **heuristic error model**: a low-abundance sequence is folded
into a more abundant one when their abundance ratio and edit distance fall within
the expected-error envelope controlled by `alpha`. It works on **merged,
dereplicated** full-length amplicons and is dramatically faster than DADA2 on
large datasets. Outputs **zOTUs**, which are equivalent to ASVs.

## Where it sits

```mermaid
flowchart LR
    A[primer-free reads] --> B[merge pairs] --> C[quality filter] --> D[dereplicate]
    D --> E[cluster_unoise<br/>denoise + minsize] --> F[uchime3_denovo] --> G[zOTUs]
    G --> H[map reads back<br/>--usearch_global] --> I[ASV table]
```

## Inputs

- Primer-free paired FASTQ (from [primer removal](../primer-removal.md)).
- The path runs **merge → filter → dereplicate → denoise** as below.

## The full shell script

Save as `scripts/unoise3_denoise.sh`; usage: `unoise3_denoise.sh 01_trimmed 04_denoised`.

```bash
#!/usr/bin/env bash
set -euo pipefail
IN=${1:-01_trimmed}
OUT=${2:-04_denoised}
THREADS=${THREADS:-4}
mkdir -p "$OUT"

# --- 1. merge + 2. quality filter, per sample (relabel keeps sample identity) ---
: > "$OUT/all.filtered.fasta"
for r1 in "$IN"/*_R1.fastq.gz; do
  r2=${r1/_R1/_R2}
  s=$(basename "$r1" _R1.fastq.gz)
  vsearch --fastq_mergepairs "$r1" --reverse "$r2" \
          --fastq_minovlen 12 --fastq_maxdiffs 10 --threads "$THREADS" \
          --fastqout - 2>> "$OUT/merge.log" \
  | vsearch --fastq_filter - \
          --fastq_maxee 1.0 --fastq_minlen 100 --fastq_maxns 0 \
          --relabel "${s}." --fasta_width 0 \
          --fastaout - 2>> "$OUT/filter.log" \
  >> "$OUT/all.filtered.fasta"
done

# --- 3. dereplicate across the whole dataset --------------------------------
vsearch --derep_fulllength "$OUT/all.filtered.fasta" \
        --sizein --sizeout --fasta_width 0 \
        --output "$OUT/derep.fasta" 2>> "$OUT/derep.log"

# --- 4. denoise (UNOISE3) ---------------------------------------------------
vsearch --cluster_unoise "$OUT/derep.fasta" \
        --minsize 8 --unoise_alpha 2.0 \
        --sizein --sizeout --fasta_width 0 \
        --centroids "$OUT/zotus.raw.fasta" 2>> "$OUT/unoise.log"

# --- 5. chimera filtering (UNOISE3 zOTUs) -----------------------------------
vsearch --uchime3_denovo "$OUT/zotus.raw.fasta" \
        --sizein --fasta_width 0 \
        --nonchimeras "$OUT/ASVs.fasta" 2>> "$OUT/uchime.log"

# strip size annotations and relabel ASV1, ASV2, …
vsearch --sortbysize "$OUT/ASVs.fasta" --sizein --sizeout \
        --relabel ASV --fasta_width 0 --output "$OUT/ASVs.relabel.fasta"
mv "$OUT/ASVs.relabel.fasta" "$OUT/ASVs.fasta"

# --- 6. build the ASV × sample table by mapping reads back ------------------
vsearch --usearch_global "$OUT/all.filtered.fasta" \
        --db "$OUT/ASVs.fasta" \
        --id 0.97 --strand plus --threads "$THREADS" \
        --otutabout "$OUT/ASV_table.tsv" 2>> "$OUT/maptable.log"

echo "UNOISE3 done: $(grep -c '^>' "$OUT/ASVs.fasta") ASVs"
```

## Parameters that matter

| Flag | Step | Meaning | Typical |
| ---- | ---- | ------- | ------- |
| `--minsize` | `cluster_unoise` | minimum abundance for a sequence to seed a zOTU | `8` (UNOISE3 default); lower to `4` for shallow data |
| `--unoise_alpha` | `cluster_unoise` | error-envelope steepness; lower = more aggressive merging | `2.0` |
| `--fastq_maxee` | filter | max expected errors of merged read | `1.0` |
| `--id` | `usearch_global` | identity for mapping reads back to zOTUs | `0.97` (use `1.0` for exact zOTU counts) |
| `--minsize` effect | — | sets the abundance floor — the main sensitivity/false-positive knob | — |

!!! info "`--minsize 8` discards singletons by design"
    UNOISE3 assumes genuine biological sequences are seen more than a few times.
    The `minsize` floor removes most error sequences cheaply. If your sequencing
    is shallow or you specifically need rare variants, lower it — but expect more
    noise that [curation](../curation/index.md) will need to clean.

??? note "`--id` when mapping reads back"
    Mapping merged reads to zOTUs at `--id 1.0` gives exact-match counts (true
    zOTU semantics). `0.97` assigns near-matches to the closest zOTU, behaving
    more like an OTU table. Pick based on whether you want strict ASV counts.

## Output

```
04_denoised/
├── ASVs.fasta           denoised, chimera-free zOTUs (relabelled ASV1…)
├── ASV_table.tsv        ASV × sample count table (vsearch --otutabout format)
├── derep.fasta          dereplicated input (intermediate)
└── *.log                per-stage logs (merge, filter, derep, unoise, uchime)
```

The `ASV_table.tsv` from `--otutabout` has `#OTU ID` as the first column header
followed by sample columns — see [File formats](../../outputs/file-formats.md).

## Quality checks

```bash
grep -c '^>' 04_denoised/ASVs.fasta            # number of ASVs
grep -c '^>' 04_denoised/derep.fasta           # unique sequences before denoising
seqkit fx2tab -nl 04_denoised/ASVs.fasta | awk '{print $2}' | sort -n | uniq -c
```

- [x] **Merge and filter rates** (in `merge.log` / `filter.log`) should be high,
      same checks as the [merging](../read-merging.md) and
      [filtering](../quality-filtering.md) pages.
- [x] **zOTU count** should be far smaller than the dereplicated count — denoising
      collapsed the error cloud.
- [x] **Length distribution** peaks at the expected amplicon length; filter
      off-target lengths with `seqkit seq -m <min> -M <max>`.

## Pitfalls

??? danger "Losing sample identity at dereplication"
    `--relabel \"${s}.\"` during filtering tags every read with its sample name so
    the final `--usearch_global` step can build a correct per-sample table.
    Skip it and your ASV table collapses to one column.

??? danger "Forgetting `--sizein --sizeout`"
    Abundance annotations (`;size=NNN`) must flow through dereplication, denoising
    and chimera detection. Drop them and UNOISE3 can't apply its abundance model.

??? danger "Setting `--minsize` too low on noisy data"
    A low floor lets error sequences through as zOTUs. Keep `8` unless you have a
    specific reason and a [curation](../curation/index.md) step to clean up after.

---

Next → [6 · Chimera filtering](../chimera-filtering.md) (already done inline above;
add a reference-based pass there if desired) or [7 · Curation](../curation/index.md).
