<span class="step-pill">STEP 2</span>

# Primer removal

## What & why

PCR primers sit at both ends of every amplicon. They are **not biological
signal** — they're the same fixed sequence on every read — but because they
contain **degenerate positions** they can introduce artefactual variation and,
crucially, they shift the reading frame and confuse denoising, chimera detection
and length filters. **Remove them before anything else.**

We use [**cutadapt**](https://cutadapt.readthedocs.io/), the standard tool for
the job. It finds the primer by sequence (not by position), tolerates the
degenerate IUPAC bases primers are full of, and can require that the primer was
actually found before keeping a read.

!!! info "Primers vs adapters"
    *Adapters* (Illumina sequencing adapters) are normally removed by the
    sequencer during demultiplexing. *Primers* (your locus-specific PCR primers)
    are not — that's this step. If FastQC flagged adapter content, add adapter
    trimming here too (`-a`/`-A` with the Illumina adapter).

## Inputs

- Demultiplexed paired-end FASTQ (`SAMPLE_R1.fastq.gz`, `SAMPLE_R2.fastq.gz`).
- Forward and reverse primer sequences (5′→3′).

## Command

### Paired-end (linked adapters, recommended)

For typical amplicons where the primer is at the **5′ start** of each read:

```bash
mkdir -p 01_trimmed
FWD=GGWACWGGWTGAACWGTWTAYCCYCC      # forward primer 5'->3'
REV=TANACYTCNGGRTGNCCRAARAAYCA      # reverse primer 5'->3'

for r1 in 00_reads/*_R1.fastq.gz; do
  r2=${r1/_R1/_R2}
  s=$(basename "$r1" _R1.fastq.gz)
  cutadapt \
    -g "$FWD" \
    -G "$REV" \
    --discard-untrimmed \
    --minimum-length 1 \
    -j 4 \
    -o "01_trimmed/${s}_R1.fastq.gz" \
    -p "01_trimmed/${s}_R2.fastq.gz" \
    "$r1" "$r2" \
    > "01_trimmed/${s}.cutadapt.log"
done
```

### Read-through into the opposite primer

If your amplicon is **shorter than the read length**, each read runs *through* the
insert and into the reverse-complement of the *other* primer at its 3′ end. Use
**linked adapters** to strip both ends in one pass:

```bash
# requires the reverse-complement of each primer
FWD_RC=$(echo "$FWD" | seqkit seq -r -p -t DNA -v)
REV_RC=$(echo "$REV" | seqkit seq -r -p -t DNA -v)

cutadapt \
  -g "$FWD;required...$REV_RC;optional" \
  -G "$REV;required...$FWD_RC;optional" \
  --discard-untrimmed -j 4 \
  -o 01_trimmed/${s}_R1.fastq.gz -p 01_trimmed/${s}_R2.fastq.gz \
  00_reads/${s}_R1.fastq.gz 00_reads/${s}_R2.fastq.gz
```

## Parameters that matter

| Flag | Meaning | Guidance |
| ---- | ------- | -------- |
| `-g` / `-G` | 5′ primer on R1 / R2 | Your forward / reverse primer, 5′→3′. |
| `--discard-untrimmed` | drop reads where the primer wasn't found | **Keep on.** A read without the primer is off-target or wrongly oriented. |
| `-e` | max error rate for the match (default 0.1) | Raise to `0.15` only if primers are long and very degenerate and you're losing too many reads. |
| `--no-indels` | disallow insertions/deletions in the match | Often sensible for primer matching. |
| `--minimum-length` | drop reads that become empty after trimming | Set to `1` (or your minimum biological length). |
| `-j` | threads | `0` = all cores. |
| `--revcomp` | also try the reverse-complement orientation | Use when libraries are **mixed-orientation** (reads in both directions). |

!!! tip "Degenerate bases are fine"
    cutadapt understands IUPAC codes (`W`, `Y`, `N`, …), so paste your primer in
    exactly as designed. Do **not** expand it yourself.

## Output

```
01_trimmed/
├── S01_R1.fastq.gz      primer-free forward reads
├── S01_R2.fastq.gz      primer-free reverse reads
├── S01.cutadapt.log     per-sample report
└── …
```

## Quality checks

The single most important number is in each log: **the fraction of read pairs
with the primer found and kept.**

```bash
# Pull the "Pairs written (passing filters)" line from every log
grep -H "Pairs written" 01_trimmed/*.cutadapt.log
```

Aggregate all logs into one view with MultiQC (it parses cutadapt natively):

```bash
multiqc -o 01_trimmed 01_trimmed
```

- [x] **>80–90%** of pairs retained for normal samples → healthy.
- [x] A **low** retention rate means wrong primer, wrong orientation, or
      pre-trimmed data. Investigate before continuing.
- [x] Read **lengths** after trimming should be uniform-ish and shorter than
      before by ~primer length.

## ITS extraction (optional)

For **fungal ITS** and other markers with hypervariable length and conserved
flanking rRNA genes, run [**ITSx**](https://microbiology.se/software/itsx/)
*after denoising* to excise the exact ITS1/ITS2 region and discard non-target
(e.g. plant, host) sequences. It belongs conceptually near primer/region handling
but operates on representative sequences:

```bash
ITSx -i 03_nonchimeric/ASVs.fasta -o 03b_itsx/ASVs \
  --save_regions ITS2 --partial 50 -E 1e-2 --cpu 4 -t all
```

| Flag | Meaning |
| ---- | ------- |
| `--save_regions` | which sub-region to output (`ITS1`, `ITS2`, or `all`) |
| `--partial` | keep partial regions ≥ N bp (rescues truncated amplicons) |
| `-E` | HMMER e-value threshold |
| `-t` | taxonomic groups to screen against (`all`, `fungi`, …) |

## Pitfalls

??? danger "Forgetting to remove primers"
    Degenerate primer positions become spurious "variants" that inflate ASV
    counts and break chimera detection. Always remove primers, even if a previous
    operator says they were "probably trimmed".

??? danger "Mixed read orientation"
    Some library preps produce reads in both orientations. If your retention rate
    is suspiciously ~50%, add `--revcomp`, or run cutadapt twice (once per
    orientation) and concatenate.

??? danger "Primers given in the wrong direction"
    `-g`/`-G` expect the primer as it appears at the **5′ start** of the read in
    5′→3′ orientation. If you're using read-through (linked) mode, the 3′ adapter
    is the **reverse-complement** of the opposite primer.

---

Next → [3 · Quality filtering](quality-filtering.md).
