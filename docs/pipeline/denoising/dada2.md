<span class="step-pill">STEP 5 · OPTION A</span>

# Denoising with DADA2

[DADA2](https://benjjneb.github.io/dada2/) resolves **Amplicon Sequence
Variants** by learning a parametric **error model** from your reads — the
probability of every base substitution at every quality score — and using it to
decide whether each rare sequence is a genuine variant or an error of a more
abundant one. Because the model is learned per sequencing run, DADA2 adapts to the
actual error profile of *your* data.

## Where it sits

```mermaid
flowchart LR
    A[primer-free reads] --> B[filterAndTrim]
    B --> C[learnErrors R1] --> D[dada R1]
    B --> E[learnErrors R2] --> F[dada R2]
    D --> G[mergePairs]
    F --> G
    G --> H[makeSequenceTable]
    H --> I[removeBimeraDenovo]
    I --> J[ASVs + table]
```

Unlike UNOISE3, DADA2 **denoises R1 and R2 separately before merging**, so it can
model the forward and reverse error profiles independently.

## Inputs

- Primer-free, **quality-filtered**, *unmerged* paired FASTQ
  (from [quality filtering](../quality-filtering.md)).
- Reads from **one sequencing run at a time** (see [Multiple runs](#multiple-runs)).

## The full R script

This is a complete, runnable script. Save as `scripts/dada2_denoise.R` and call
it from the [quickstart](../../getting-started/quickstart.md).

```r
#!/usr/bin/env Rscript
suppressMessages(library(dada2))

# --- paths (edit or pass as args) ------------------------------------------
inDir  <- "01_trimmed"      # primer-free reads
outDir <- "04_denoised"
dir.create(outDir, showWarnings = FALSE, recursive = TRUE)

fwd <- sort(list.files(inDir, pattern = "_R1.fastq.gz$", full.names = TRUE))
rev <- sort(list.files(inDir, pattern = "_R2.fastq.gz$", full.names = TRUE))
sample.names <- sub("_R1.fastq.gz$", "", basename(fwd))

# --- 1. quality filtering & truncation -------------------------------------
filtF <- file.path(outDir, "filtered", paste0(sample.names, "_R1.fastq.gz"))
filtR <- file.path(outDir, "filtered", paste0(sample.names, "_R2.fastq.gz"))
names(filtF) <- names(filtR) <- sample.names

out <- filterAndTrim(fwd, filtF, rev, filtR,
                     truncLen = c(0, 0),    # set from plotQualityProfile()
                     maxEE    = c(2, 2),
                     truncQ   = 2, maxN = 0, rm.phix = TRUE,
                     compress = TRUE, multithread = TRUE)

# --- 2. learn error models (per run) ---------------------------------------
errF <- learnErrors(filtF, multithread = TRUE)
errR <- learnErrors(filtR, multithread = TRUE)
# plotErrors(errF, nominalQ = TRUE)   # inspect: points should track the fit

# --- 3. denoise ------------------------------------------------------------
dadaF <- dada(filtF, err = errF, multithread = TRUE)
dadaR <- dada(filtR, err = errR, multithread = TRUE)

# --- 4. merge pairs --------------------------------------------------------
merged <- mergePairs(dadaF, filtF, dadaR, filtR,
                     minOverlap = 12, maxMismatch = 0, verbose = TRUE)

# --- 5. sequence table -----------------------------------------------------
seqtab <- makeSequenceTable(merged)

# --- 6. remove chimeras ----------------------------------------------------
seqtab.nochim <- removeBimeraDenovo(seqtab, method = "consensus",
                                    multithread = TRUE, verbose = TRUE)

# --- 7. write outputs (ASV FASTA + count table + read tracking) ------------
asv.seqs <- colnames(seqtab.nochim)
asv.ids  <- paste0("ASV", seq_along(asv.seqs))

# ASVs.fasta
fa <- file.path(outDir, "ASVs.fasta")
writeLines(as.vector(rbind(paste0(">", asv.ids), asv.seqs)), fa)

# ASV_table.tsv  (rows = ASVs, cols = samples)
tab <- t(seqtab.nochim); rownames(tab) <- asv.ids
write.table(data.frame(ASV_ID = rownames(tab), tab, check.names = FALSE),
            file.path(outDir, "ASV_table.tsv"),
            sep = "\t", quote = FALSE, row.names = FALSE)

# read-tracking ledger
getN <- function(x) sum(getUniques(x))
track <- cbind(out,
               denoisedF = sapply(dadaF, getN),
               denoisedR = sapply(dadaR, getN),
               merged    = sapply(merged, getN),
               nonchim   = rowSums(seqtab.nochim))
write.table(data.frame(sample = sample.names, track),
            file.path(outDir, "read_tracking.tsv"),
            sep = "\t", quote = FALSE, row.names = FALSE)

message("DADA2 done: ", length(asv.ids), " ASVs")
```

!!! note "Chimera removal is included here"
    DADA2's `removeBimeraDenovo` already strips chimeras, so the standalone
    [chimera step](../chimera-filtering.md) is optional for the DADA2 path — run
    it only if you also want **reference-based** chimera detection.

## Parameters that matter

| Parameter | Step | Meaning | Guidance |
| --------- | ---- | ------- | -------- |
| `truncLen` | filter | hard-truncate R1/R2 | from `plotQualityProfile`; keep `R1+R2 ≥ amplicon+12` |
| `maxEE` | filter | max expected errors | `c(2,2)`; loosen R2 for poor runs |
| `pool` | `dada` | `FALSE` / `TRUE` / `"pseudo"` | `"pseudo"` improves detection of rare ASVs shared across samples at modest cost |
| `OMEGA_A` | `dada` | abundance p-value threshold | default `1e-40`; lower = more conservative |
| `minOverlap` | merge | min overlap to merge | `12` |
| `maxMismatch` | merge | mismatches allowed in overlap | `0` |
| `method` | chimera | `"consensus"` / `"pooled"` | `"consensus"` is standard |

??? tip "`pool` setting — the main accuracy/speed lever"
    - `pool = FALSE` (default): each sample denoised independently — fastest.
    - `pool = "pseudo"`: information about ASVs is shared across samples in a
      second pass — recovers rare, cross-sample ASVs with near-independent speed.
      **Recommended default for most studies.**
    - `pool = TRUE`: full pooling — most sensitive, slowest, memory-heavy.

## Multiple runs

DADA2's error model is **run-specific**. With several sequencing runs:

1. Run steps 1–6 **separately per run**, producing one `seqtab.nochim` each.
2. Merge the tables: `seqtab <- mergeSequenceTables(tab1, tab2, ...)`.
3. Run `removeBimeraDenovo` **once** on the merged table.

```r
st.all <- mergeSequenceTables(st.run1, st.run2, st.run3)
seqtab.nochim <- removeBimeraDenovo(st.all, method = "consensus", multithread = TRUE)
```

## Output

```
04_denoised/
├── ASVs.fasta            denoised, chimera-free ASV sequences
├── ASV_table.tsv         ASV × sample count table
├── read_tracking.tsv     reads surviving each step, per sample
└── filtered/             intermediate filtered reads
```

## Quality checks

- [x] **Inspect `plotErrors(errF)`** — observed error points should follow the
      fitted black line and decline with quality. A bad fit (points far above the
      line) means too few reads or a problematic run.
- [x] **Read-tracking** — you should retain a large majority of reads from input
      to `nonchim`. A big drop at `merged` ⇒ truncation too aggressive; a big drop
      at `nonchim` ⇒ many chimeras (check primer removal).
- [x] **ASV length distribution** should peak at the expected amplicon length:
      ```r
      table(nchar(getSequences(seqtab.nochim)))
      ```
      Trim off-target lengths: `seqtab2 <- seqtab.nochim[, nchar(colnames(seqtab.nochim)) %in% 300:320]`.

## Pitfalls

??? danger "Combining runs before learning errors"
    Never pool reads from multiple runs into one `learnErrors`. The whole point of
    DADA2 is a per-run model. Denoise per run, merge tables afterwards.

??? danger "Too few reads to learn a model"
    `learnErrors` needs enough reads (it uses ~1e8 bases by default). Tiny test
    sets can give shaky models — fine for a smoke test, not for interpretation.

??? danger "Off-target lengths left in"
    Non-target amplification shows up as ASVs far from the expected length. Filter
    the sequence table by length before downstream steps.

---

Next → [6 · Chimera filtering](../chimera-filtering.md) (optional after DADA2) or
straight to [7 · Curation](../curation/index.md).
