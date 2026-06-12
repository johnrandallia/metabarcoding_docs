<span class="step-pill">STEP 4</span>

# Read merging

## What & why

Paired-end sequencing reads the amplicon from both ends. When the amplicon is
short enough, R1 and R2 **overlap** in the middle and can be **merged** into a
single, full-length, higher-confidence sequence — the overlap region is read
twice, so disagreements are resolved and quality is recomputed.

Where merging happens depends on your denoiser:

- **UNOISE3 path:** merge **first**, then filter/denoise the merged amplicons.
- **DADA2 path:** denoise R1 and R2 **separately first**, then merge the denoised
  pairs with `mergePairs`. (Covered on the [DADA2 page](denoising/dada2.md);
  the principles below still apply.)

## UNOISE3 / vsearch merging

```bash
mkdir -p 02_merged
for r1 in 01_trimmed/*_R1.fastq.gz; do
  r2=${r1/_R1/_R2}
  s=$(basename "$r1" _R1.fastq.gz)
  vsearch \
    --fastq_mergepairs "$r1" --reverse "$r2" \
    --fastqout "02_merged/${s}.merged.fastq" \
    --fastq_minovlen 12 \
    --fastq_maxdiffs 10 \
    --fastq_allowmergestagger \
    --fastq_eeout \
    --relabel "${s}." \
    --threads 4 \
    2> "02_merged/${s}.merge.log"
done
```

## Parameters that matter

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `--fastq_minovlen` | minimum overlap length to accept a merge | `12` (raise to `20–50` for stricter merging) |
| `--fastq_maxdiffs` | max mismatches allowed in the overlap | `10` |
| `--fastq_maxns` | max ambiguous bases in the merged read | `0` |
| `--fastq_allowmergestagger` | allow reads that overhang each other (very short amplicons) | on for read-through |
| `--fastq_minmergelen` / `--fastq_maxmergelen` | length window for accepted merges | bracket your amplicon |
| `--relabel` | prefix headers with sample name | preserves sample identity |

!!! info "Overlap length is the lever"
    A longer required overlap (`--fastq_minovlen 30`) yields more confident merges
    but discards pairs whose amplicon is too long to overlap enough. Match it to
    your insert size: `overlap ≈ 2·read_len − amplicon_len`.

## Output

```
02_merged/
├── S01.merged.fastq     full-length merged amplicons
├── S01.merge.log        merge rate report
└── …
```

## Quality checks

The crucial number is the **merge rate** — fraction of pairs successfully merged:

```bash
grep -H "Merged" 02_merged/*.merge.log
```

- [x] **>70–80%** merged is healthy for a well-designed amplicon.
- [x] A **low** merge rate almost always means the reads don't overlap enough —
      caused by over-truncation in [quality filtering](quality-filtering.md), or
      an amplicon longer than `2 × read length − minimum overlap`.
- [x] The **merged length distribution** should peak at your expected amplicon
      length. A second peak often indicates non-target amplification.

```bash
seqkit fx2tab -nl 02_merged/S01.merged.fastq | awk '{print $2}' | sort -n | uniq -c
```

## Single-end or non-overlapping reads

??? question "My amplicon is too long to overlap"
    If R1 and R2 don't reach each other (e.g. full-length ITS or 18S on 2×250),
    you have two options: (1) treat the data as **single-end** and use R1 only,
    or (2) **concatenate** R1 + reverse-complement(R2) with a spacer
    (`--fastq_join` / DADA2 `justConcatenate=TRUE`) instead of merging. Merging
    is always preferable when overlap exists.

## Pitfalls

??? danger "Merging before removing primers"
    Primers in the overlap region create artefactual mismatches and depress the
    merge rate. Always [remove primers](primer-removal.md) first.

??? danger "Accepting merges with too few overlapping bases"
    A 5 bp overlap can align by chance and produce wrong merged sequences. Keep
    `--fastq_minovlen` at a sensible minimum (≥12, ideally more).

---

Next → [5 · Denoising](denoising/index.md), where you choose DADA2 or UNOISE3.
