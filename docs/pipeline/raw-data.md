<span class="step-pill">STEP 1</span>

# Raw data & input requirements

Before any tool runs, get your inputs into the expected shape. Garbage in,
garbage out applies doubly to metabarcoding — most "weird results" trace back to
mislabelled samples, mixed primer orientations, or undemultiplexed data.

## What the pipeline expects

- **Demultiplexed** FASTQ files: one file (single-end) or one **pair** (R1/R2)
  **per sample**. If your data is still one big file with inline barcodes, you
  must demultiplex first (your sequencing core usually does this).
- **Gzipped** is fine and preferred (`.fastq.gz`).
- A consistent **naming convention** so forward/reverse mates are unambiguous.
- The **primer sequences** used for amplification (forward and reverse).
- A record of **which sequencing run** each sample came from — error models and
  tag-jump filtering are computed **per run**.

## Recommended file naming

```
SAMPLEID_R1.fastq.gz      # forward reads
SAMPLEID_R2.fastq.gz      # reverse reads
```

`SAMPLEID` should contain no spaces or dots beyond the extension. Keep a
`metadata.tsv` mapping each sample to its run, primers, and biological metadata:

```tsv
sample_id    run      forward_primer                 reverse_primer            group
S01          run1     GGWACWGGWTGAACWGTWTAYCCYCC     TANACYTCNGGRTGNCCRAARAAYCA   lake
S02          run1     GGWACWGGWTGAACWGTWTAYCCYCC     TANACYTCNGGRTGNCCRAARAAYCA   lake
S03          run2     GGWACWGGWTGAACWGTWTAYCCYCC     TANACYTCNGGRTGNCCRAARAAYCA   river
```

!!! warning "Always include negative controls"
    Extraction blanks, PCR blanks and (ideally) a mock community belong in the
    run. They are your only empirical handle on contamination and tag-jumping,
    and several later steps ([tag-jump filtering](quality-filtering.md#tag-jump-filtering),
    [curation](curation/index.md)) are far more defensible when you can show what
    the blanks contained.

## Inspect before you run

A few minutes of QC here saves hours later.

```bash
# How many reads per sample? (quick sanity check for failed samples)
seqkit stats -T tests/data/reads/*.fastq.gz

# Per-base quality, adapter content, length distribution
fastqc -t 4 -o 00_qc tests/data/reads/*.fastq.gz
multiqc -o 00_qc 00_qc          # aggregate into one report
```

Open `00_qc/multiqc_report.html` and check:

- [x] **Read counts** are in the expected ballpark and roughly even across
      samples (blanks should be near-empty).
- [x] **Per-base quality** stays high; note where R2 quality drops — that informs
      your [truncation lengths](quality-filtering.md).
- [x] **Adapter content** — Illumina adapters should already be removed by the
      sequencer; if not, trim them in [the next step](primer-removal.md).
- [x] **Sequence length** matches your expected amplicon + primer length.

## Are the primers still on the reads?

This determines what the next step does. Peek at the first few reads:

```bash
seqkit head -n 4 tests/data/reads/S01_R1.fastq.gz | seqkit seq -s
```

If the start of the reads matches your forward primer (allowing for degenerate
bases), the primers are **present** and must be removed. If your core already
trimmed them, you can skip primer removal — but verify, don't assume.

??? question "Single-end data?"
    Everything works with single-end reads; you simply skip
    [read merging](read-merging.md) and run the denoiser in single-end mode.
    The step pages note the single-end variant where it differs.

??? question "Multiple sequencing runs?"
    Keep runs in separate folders through denoising. DADA2 must
    [learn errors per run](denoising/dada2.md#multiple-runs); merge the per-run
    feature tables only **after** denoising. Tag-jump filtering is also per run.

## Output of this step

Nothing is modified yet — but you should now have:

- a tidy folder of consistently named, demultiplexed FASTQ files,
- a `metadata.tsv`,
- a QC report you've actually looked at,
- a decision on whether primers are present.

---

Next → [2 · Primer removal](primer-removal.md).
