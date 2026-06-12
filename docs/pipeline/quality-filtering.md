<span class="step-pill">STEP 3</span>

# Quality filtering

## What & why

Sequencing quality decays along a read, especially on R2. Low-quality tails feed
the denoiser bad data and inflate the apparent number of variants. **Quality
filtering** discards or truncates reads so the denoiser sees clean input.

The two denoising paths filter at slightly different points (because DADA2 needs
per-base quality scores from *unmerged* reads, while UNOISE3 filters *merged*
reads). Pick the tab matching your [denoiser](denoising/index.md).

The key metric is **expected errors (EE)**: the sum of per-base error
probabilities across a read. `maxEE = 2` means "discard any read expected to
contain more than 2 errors" — far more principled than a hard quality cutoff.

## DADA2 path

DADA2 filters **before** denoising, on R1 and R2 separately, with `filterAndTrim`.
This is also where you **truncate** reads to drop low-quality tails.

```r
library(dada2)
filterAndTrim(
  fwd = fwdFiles, filt = fwdFilt,
  rev = revFiles, filt.rev = revFilt,
  truncLen = c(0, 0),     # set from your quality profiles (see below)
  maxEE    = c(2, 2),     # max expected errors, R1 / R2
  maxN     = 0,           # DADA2 requires zero Ns
  truncQ   = 2,           # truncate at first base <= Q2
  minLen   = 50,
  rm.phix  = TRUE,
  compress = TRUE, multithread = TRUE, matchIDs = TRUE
)
```

Choose `truncLen` from the quality profiles:

```r
plotQualityProfile(fwdFiles[1:2])   # find where median quality drops
plotQualityProfile(revFiles[1:2])
```

!!! warning "Truncation must not break merging"
    `truncLen_R1 + truncLen_R2` must exceed `amplicon_length + 12` so the mates
    still overlap by ≥12 bp. Truncate aggressively enough to drop the bad tail,
    but never so much that the reads no longer overlap.

| Parameter | Meaning | Typical |
| --------- | ------- | ------- |
| `truncLen` | hard-truncate R1/R2 to these lengths | from quality profiles; `0` = no truncation |
| `maxEE` | max expected errors per read | `c(2, 2)`; loosen R2 to `c(2, 5)` for poor R2 |
| `truncQ` | truncate at first base ≤ this quality | `2` |
| `maxN` | max ambiguous bases | `0` (required by DADA2) |
| `rm.phix` | remove PhiX spike-in reads | `TRUE` |

## UNOISE3 / vsearch path

Here reads are [merged first](read-merging.md), then the **merged** reads are
quality-filtered as whole amplicons:

```bash
vsearch \
  --fastq_filter 03_merged/${s}.merged.fastq \
  --fastq_maxee 1.0 \
  --fastq_minlen 100 \
  --fastq_maxlen 600 \
  --fastq_maxns 0 \
  --fastaout 03_filtered/${s}.filtered.fasta \
  --relabel "${s}." --fasta_width 0
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `--fastq_maxee` | max expected errors for the whole merged read | `1.0` |
| `--fastq_minlen` / `--fastq_maxlen` | length window | bracket your expected amplicon |
| `--fastq_maxns` | max ambiguous bases | `0` |
| `--relabel` | prefix sequence headers with the sample name | keeps sample identity through dereplication |

!!! note "Why `maxee=1` here but `2` for DADA2?"
    DADA2's `maxEE` applies to each *unmerged* read; vsearch's applies to the
    *full merged* amplicon (≈ both reads combined), so a stricter value is the
    comparable choice.

## Tag-jump filtering

On patterned flow cells (NovaSeq, HiSeq 4000, NextSeq), a small fraction of reads
are mis-assigned to the wrong sample — **tag-jumping** / index hopping. This is
applied **per sequencing run** to the feature table, after denoising, using the
UNCROSS2 logic: a feature's count in a sample is set to zero if it is below a
fraction `f` of that feature's total abundance across the run.

```bash
# Applied to the ASV/OTU table (rows = features, cols = samples)
# zero out cell if count_ij < f * rowsum_i ; default f = 0.01 (1%)
python scripts/tagjump_filter.py \
  --table 04_denoised/ASV_table.tsv \
  --f 0.01 --p 1 \
  --out 04_denoised/ASV_table.tagfilt.tsv
```

| Parameter | Meaning | Typical |
| --------- | ------- | ------- |
| `f` | tag-jump rate threshold (fraction of feature total) | `0.01` (1%); use `0.03` for high-multiplex NovaSeq runs |
| `p` | exponent shaping the threshold curve | `1` |

!!! tip "Validate `f` with your blanks and mock"
    The right `f` is the smallest value that empties your negative controls of
    cross-talk without erasing real low-abundance detections in true samples.
    This is exactly why [negative controls](raw-data.md) matter.

## Output

```
03_filtered/ (or DADA2 filtered/)   quality-filtered reads, per sample
```

## Quality checks

```bash
seqkit stats -T 03_filtered/*.f*           # reads surviving per sample
```

- [x] Retention should be high (often >70–90%); a sample that loses almost
      everything had poor sequencing — flag it.
- [x] In DADA2, the printed reads-in/reads-out table is your read-tracking
      ledger; keep it. Most reads should survive filtering.

## Pitfalls

??? danger "Over-truncating until reads can't merge"
    The #1 DADA2 mistake. If almost no pairs merge later, your `truncLen` values
    are too short. Re-check `truncLen_R1 + truncLen_R2 ≥ amplicon + 12`.

??? danger "Leaving Ns in for DADA2"
    DADA2 rejects reads with any `N`. `maxN=0` is required; reads with ambiguous
    bases are dropped, not fixed.

---

Next → [4 · Read merging](read-merging.md).
