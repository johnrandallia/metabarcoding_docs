# Quickstart

Run the entire pipeline end-to-end on the bundled
[test dataset](../testing/test-data.md) — from raw FASTQ to a curated,
taxonomically annotated feature table — in a few minutes. This is the fastest way
to learn the moving parts before pointing them at real data.

!!! note "Prerequisite"
    Install the pipeline environment first → [Installation](installation.md).
    Then either prefix every command with `pixi run -e pipeline …` or enter the
    environment once with `pixi shell -e pipeline`.

## The 60-second version

```bash
pixi shell -e pipeline          # enter the toolchain
pixi run test                   # run the bundled smoke test end-to-end
```

`pixi run test` executes [`tests/run_smoke_test.sh`](../testing/test-data.md),
which runs the default path (cutadapt → DADA2 → chimera removal → MUMU → BLAST)
and checks that the expected outputs appear. If it finishes with
`✅ Smoke test passed`, your installation is good.

## The guided version

Below is the *same* workflow, broken into the steps you'll meet again in the
[Pipeline](../pipeline/overview.md) section. Run it in a scratch directory.

### 0. Set up

```bash
mkdir -p run && cd run
RAW=../tests/data/reads          # bundled paired-end FASTQ, one pair per sample
FWD=GGWACWGGWTGAACWGTWTAYCCYCC   # example COI forward primer (mlCOIintF)
REV=TANACYTCNGGRTGNCCRAARAAYCA   # example COI reverse primer (jgHCO2198)
```

### 1. Remove primers

```bash
mkdir -p 01_trimmed
for r1 in "$RAW"/*_R1.fastq.gz; do
  r2=${r1/_R1/_R2}
  s=$(basename "$r1" _R1.fastq.gz)
  cutadapt -g "$FWD" -G "$REV" \
    --discard-untrimmed -j 4 \
    -o "01_trimmed/${s}_R1.fastq.gz" -p "01_trimmed/${s}_R2.fastq.gz" \
    "$r1" "$r2" > "01_trimmed/${s}.cutadapt.log"
done
```

→ [Primer removal](../pipeline/primer-removal.md)

### 2. Denoise (choose one)

=== "DADA2 (ASVs)"

    ```bash
    Rscript ../scripts/dada2_denoise.R \
      --input 01_trimmed --output 02_dada2 \
      --trunc-len-f 0 --trunc-len-r 0 --max-ee-f 2 --max-ee-r 2
    # → 02_dada2/ASVs.fasta, 02_dada2/ASV_table.tsv
    ```

    → [DADA2](../pipeline/denoising/dada2.md)

=== "UNOISE3 (zOTUs)"

    ```bash
    # merge, filter, dereplicate, then denoise
    bash ../scripts/unoise3_denoise.sh 01_trimmed 02_unoise
    # → 02_unoise/ASVs.fasta, 02_unoise/ASV_table.tsv
    ```

    → [UNOISE3](../pipeline/denoising/unoise3.md)

### 3. Remove chimeras

```bash
vsearch --uchime3_denovo 02_dada2/ASVs.fasta \
  --nonchimeras 03_nonchimeric/ASVs.fasta \
  --fasta_width 0
```

→ [Chimera filtering](../pipeline/chimera-filtering.md)

### 4. (Optional) Cluster into 97% OTUs

```bash
vsearch --cluster_size 03_nonchimeric/ASVs.fasta \
  --id 0.97 --centroids 04_otus/OTUs.fasta \
  --sizein --sizeout --fasta_width 0
```

→ [Clustering](../pipeline/clustering.md)

### 5. Curate (choose based on marker)

=== "MUMU (any marker)"

    ```bash
    # build a self-match list, then curate
    vsearch --usearch_global 03_nonchimeric/ASVs.fasta \
      --db 03_nonchimeric/ASVs.fasta --self \
      --id 0.84 --iddef 1 --userfields query+target+id \
      --maxaccepts 0 --query_cov 0.9 --userout 05_mumu/match_list.txt

    mumu --otu_table 02_dada2/ASV_table.tsv \
         --match_list 05_mumu/match_list.txt \
         --new_otu_table 05_mumu/curated_table.tsv \
         --log 05_mumu/mumu.log
    ```

    → [MUMU](../pipeline/curation/mumu.md)

=== "metaMATE (COI)"

    ```bash
    metamate find -A 03_nonchimeric/ASVs.fasta \
      -M 02_dada2/ASV_table.tsv \
      -R ../tests/data/coi_references.fasta \
      -S ../tests/data/specifications.txt \
      --expectedlength 313 --percentvar 0 --table 5 \
      -o 05_metamate
    # inspect 05_metamate/*_results.csv, pick an index, then:
    metamate dump -A 03_nonchimeric/ASVs.fasta \
      -C 05_metamate/*_resultcache -i <index> -o 05_metamate/filtered
    ```

    → [metaMATE](../pipeline/curation/metamate.md)

### 6. Assign taxonomy

```bash
blastn -query 05_mumu/curated.fasta \
  -db ../tests/data/refdb/coi \
  -outfmt '6 qseqid sseqid pident length evalue bitscore staxids' \
  -max_target_seqs 5 -evalue 1e-10 -num_threads 4 \
  > 06_taxonomy/blast.tsv
```

→ [Taxonomy](../pipeline/taxonomy.md)

## What you should have

```
run/
├── 01_trimmed/            primer-free reads + per-sample logs
├── 02_dada2/             ASVs.fasta + ASV_table.tsv
├── 03_nonchimeric/       chimera-free ASVs
├── 04_otus/              (optional) 97% OTUs
├── 05_mumu/              curated table + match list + log
└── 06_taxonomy/          BLAST hits per feature
```

That curated feature table + FASTA + taxonomy is your analysis-ready output. See
[Outputs](../outputs/file-formats.md) for the exact schemas.

---

Now read the [Pipeline overview](../pipeline/overview.md) to understand each step
and tune it for your own data.
