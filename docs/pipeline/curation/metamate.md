<span class="step-pill">STEP 8 · OPTION B</span>

# Curation with metaMATE

[**metaMATE**](https://github.com/tjcreedy/metamate) (metabarcoding Multiple
Abundance Threshold Evaluator) is built for **protein-coding mitochondrial
markers** — above all **COI**. These markers suffer from **NUMTs** (nuclear copies
of mitochondrial genes) and **pseudogenes**: sequences that pass denoising and
chimera filters but are not authentic mitochondrial haplotypes. metaMATE finds and
removes them using signal the rest of the pipeline ignores: the **reading frame**.

!!! info "Use this for coding markers only"
    metaMATE's core checks are **translation** (does the sequence have an
    uninterrupted open reading frame?) and **reference matching**. Those only make
    sense for protein-coding loci. For rRNA/ITS, use [MUMU](mumu.md) instead.

## The idea

metaMATE splits your ASVs into two **validated control sets**:

- **Validated authentic (a-ASVs):** match trusted reference sequences closely →
  almost certainly real haplotypes.
- **Validated non-authentic (na-ASVs):** wrong length and/or contain **stop
  codons** in the expected reading frame → almost certainly NUMTs/pseudogenes.

It then sweeps a **range of abundance-based filtering thresholds**, structured by
category (whole dataset / per-library / per-clade / per-taxon), and **scores each
threshold set** by how well it removes the known na-ASVs while retaining the known
a-ASVs. You inspect the scores and choose a threshold; metaMATE then applies it.

Two subcommands:

- **`find`** — evaluate many threshold strategies, output a scored results table.
- **`dump`** — apply one chosen threshold set and write the filtered ASVs.

This deliberate two-step design stops you from blindly auto-filtering.

## Inputs

| Input | Flag | What it is |
| ----- | ---- | ---------- |
| ASV FASTA | `-A` | chimera-free `ASVs.fasta` |
| Abundance | `-M` (table) or `-L` (per-library files) | your `ASV_table.tsv`, or per-sample read files |
| References | `-R` | trusted authentic sequences for expected taxa (defines a-ASVs) |
| Specifications | `-S` | the filtering strategies to test (find mode) |
| Genetic code | `-s` | NCBI translation table number (e.g. `5` = invertebrate mito) |
| Expected length | `--expectedlength` / `--percentvar` | target amplicon length & tolerance |

### The specifications file

Specifications describe **which abundance thresholds to test**. Each term has a
**category**, a **metric**, and **threshold values**:

- **Category:** `total` (whole dataset), `library` (per sample), `clade`
  (phylogenetic groups metaMATE builds), or `taxon`.
- **Metric:** `n` (absolute read count) or `p` (proportional abundance).
- **Thresholds:** a value, a range `min-max/step`, or a list.

```text
# specifications.txt — test proportional thresholds within library×clade bins,
# and absolute count thresholds across the whole dataset
[library|clade; p; 0.001-0.05/0.001]
[total; n; 1-10/1]
```

Terms combine with `+` (test sequentially) or `*` (test simultaneously). Start
simple; expand once you see how scores respond.

## Step 1 — `find`

```bash
mkdir -p 07_metamate
metamate find \
  -A 05_nonchimeric/ASVs.fasta \
  -M 05_nonchimeric/ASV_table.tsv \
  -R references/coi_authentic.fasta \
  -S specifications.txt \
  -s 5 \
  --expectedlength 313 --percentvar 0 \
  --threads 4 \
  -o 07_metamate/find
```

| Flag | Meaning | Guidance |
| ---- | ------- | -------- |
| `-s` | NCBI genetic code for stop-codon checks | `5` invertebrate mito (COI); pick yours |
| `--expectedlength` | target amplicon length (bp) | your trimmed amplicon length |
| `--percentvar` | allowed % length deviation | `0` for fixed-length markers like COI |
| `-d / --divergence` | clade-delimitation divergence | controls how clade bins are formed |
| `--refmatchlength` | min alignment length for a reference match | guards against short spurious hits |
| `-y / --anyfail` | reject if it fails the threshold in *any* bin | stricter filtering |
| `-t / --threads` | parallelism | set to core count |

### Read the results

`find` writes `…_results.csv`. Each row is one threshold set with:

- a **result index** (you'll pass this to `dump`),
- **accuracy / precision / recall** against the control sets,
- counts of retained vs rejected ASVs, overall and per control group.

metaMATE **does not auto-pick** a threshold — by design. Open the results and
choose the index that best balances your tolerance:

- **High precision** — few non-authentic survive (clean, but you may lose some
  real low-abundance haplotypes).
- **High recall** — few authentic lost (sensitive, but more NUMTs slip through).
- **Accuracy** — overall best classification of the control sequences.

```bash
# quick peek at the best-accuracy rows
column -s, -t 07_metamate/find/*_results.csv | sort -t' ' -k? | head
```

## Step 2 — `dump`

Apply your chosen index to emit the filtered ASVs:

```bash
metamate dump \
  -A 05_nonchimeric/ASVs.fasta \
  -C 07_metamate/find/*_resultcache \
  -i 15 \
  -o 07_metamate/filtered
# → 07_metamate/filtered.fasta : authentic ASVs only
```

| Flag | Meaning |
| ---- | ------- |
| `-C` | the `_resultcache` written by `find` |
| `-i` | the result index you chose from `_results.csv` |
| `-o` | output prefix for the filtered FASTA |

Then subset the count table to the surviving ASVs:

```bash
grep '^>' 07_metamate/filtered.fasta | sed 's/^>//; s/ .*//' > 07_metamate/keep.ids
( head -1 05_nonchimeric/ASV_table.tsv
  grep -Fwf 07_metamate/keep.ids 05_nonchimeric/ASV_table.tsv
) > 07_metamate/curated_table.tsv
```

## Output

```
07_metamate/
├── find/
│   ├── *_results.csv      scored threshold sets (choose an index here)
│   ├── *_resultcache      cached state for dump
│   ├── *_control.txt      validated authentic / non-authentic designations
│   ├── *_clades.csv       clade assignments
│   └── *.nwk              UPGMA tree (if metaMATE built one)
├── filtered.fasta        authentic ASVs after applying your chosen threshold
└── curated_table.tsv     count table subset to surviving ASVs
```

## Quality checks

- [x] In `…_control.txt`, confirm the **validated non-authentic** set is
      non-trivial — if metaMATE found no stop-codon/length-failing ASVs, either
      your data is unusually clean or `--expectedlength`/`-s` are wrong.
- [x] Sanity-check `--expectedlength` against your actual ASV length distribution
      (`seqkit fx2tab -nl`). A wrong target length mislabels everything.
- [x] Inspect the chosen threshold's **recall** — you don't want to be discarding
      a large fraction of genuine haplotypes to chase the last few NUMTs.
- [x] Compare ASV counts before/after; the removed sequences should skew toward
      **low abundance** and **off-frame**.

## Combine with MUMU?

For COI, a common best-practice order is **metaMATE → MUMU**: metaMATE removes
pseudogenes/NUMTs using the reading frame, then [MUMU](mumu.md) merges any
remaining abundance satellites by co-occurrence. Run metaMATE first because it
*removes* features (changing abundances) that MUMU then reasons over.

## Pitfalls

??? danger "Wrong genetic code or expected length"
    The stop-codon check depends on `-s` (translation table) and the reading frame
    implied by `--expectedlength`. Get either wrong and authentic sequences get
    flagged as non-authentic. Double-check the NCBI table for your taxon (e.g. `5`
    for invertebrate mitochondria).

??? danger "Treating the scores as an automatic answer"
    metaMATE intentionally refuses to choose for you. Read `…_results.csv`, weigh
    precision vs recall for *your* question, and pick deliberately.

??? danger "Using metaMATE on a non-coding marker"
    No reading frame, no stop codons — the core signal is absent. Use
    [MUMU](mumu.md) for ITS/16S/18S.

---

Next → [9 · Taxonomy](../taxonomy.md).
