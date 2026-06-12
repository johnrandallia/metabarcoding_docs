<span class="step-pill">STEP 7 · OPTIONAL</span>

# Clustering into OTUs

## What & why

Denoising gives you **ASVs** — exact sequences. **Clustering** groups ASVs that
are more than a similarity threshold alike into **OTUs**, collapsing
within-species and intragenomic variation into single units. This step is
**optional**: skip it to report ASVs, run it to report OTUs, or do both from the
same denoised input.

See [ASVs vs OTUs](../getting-started/core-concepts.md#asvs-vs-otus) for when
each is appropriate. In short: cluster when your marker has high intragenomic
variation, when over-splitting is a concern, or when you need continuity with
historical 97%-OTU datasets.

!!! tip "Cluster the ASVs, not the raw reads"
    Modern best practice is **denoise first, then cluster the ASVs**. ASVs are
    already error-free, so clustering them is fast and the resulting OTUs are
    cleaner than clustering raw reads ever was.

## Inputs

- Chimera-free `ASVs.fasta` and `ASV_table.tsv`
  (from [chimera filtering](chimera-filtering.md)), with `;size=` abundance
  annotations (add them from the table if missing).

## Option A — vsearch greedy clustering (classic 97%)

```bash
mkdir -p 06_otus
# ensure size annotations are present on the FASTA headers
vsearch --cluster_size 05_nonchimeric/ASVs.fasta \
  --id 0.97 \
  --sizein --sizeout \
  --strand plus \
  --centroids 06_otus/OTUs.fasta \
  --uc 06_otus/clusters.uc \
  --relabel OTU --fasta_width 0 \
  --threads 4
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `--id` | similarity threshold | `0.97` (classic), `0.98–0.99` for finer resolution |
| `--cluster_size` | greedy clustering, abundance-ordered | recommended over `--cluster_smallmem` |
| `--strand` | match strand | `plus` (data already oriented) |
| `--uc` | cluster membership map (`.uc`) | needed to remap the count table |
| `--relabel` | rename centroids `OTU1…` | keeps IDs clean |

## Option B — SWARM (threshold-free)

[SWARM](https://github.com/torognes/swarm) clusters by **local linking** with a
small distance `d`, avoiding a hard global threshold and a fixed centroid. It
produces more natural, robust clusters — especially good when you don't want to
defend an arbitrary 97%.

```bash
# SWARM needs dereplicated, size-annotated input, one sequence per line
swarm -d 1 -f -z \
  -o 06_otus/swarm_clusters.txt \
  -s 06_otus/swarm_stats.txt \
  -w 06_otus/OTUs.fasta \
  05_nonchimeric/ASVs.fasta
```

| Flag | Meaning | Typical |
| ---- | ------- | ------- |
| `-d` | max differences between linked amplicons | `1` (fastest, fine for denoised input) |
| `-f` | fastidious mode — bridges light gaps between clusters | recommended with `-d 1` |
| `-z` | accept `;size=` (usearch-style) abundance | required for our headers |
| `-w` | write OTU representative (seed) sequences | → `OTUs.fasta` |
| `-s` | per-cluster statistics | useful for QC |

## Rebuild the OTU count table

Clustering maps many ASVs to one OTU; sum their counts. From a vsearch `.uc` or
SWARM cluster file, collapse the ASV table rows:

```bash
# vsearch: collapse ASV_table rows by cluster membership in clusters.uc
python scripts/collapse_table.py \
  --table 05_nonchimeric/ASV_table.tsv \
  --uc    06_otus/clusters.uc \
  --out   06_otus/OTU_table.tsv

# or directly: vsearch can build the OTU table by mapping reads to centroids
vsearch --usearch_global 04_denoised/all.filtered.fasta \
  --db 06_otus/OTUs.fasta --id 0.97 --strand plus \
  --otutabout 06_otus/OTU_table.tsv --threads 4
```

## Output

```
06_otus/
├── OTUs.fasta           one representative sequence per OTU
├── OTU_table.tsv        OTU × sample count table
├── clusters.uc          (vsearch) ASV→OTU membership map
└── swarm_stats.txt      (SWARM) per-cluster statistics
```

## Quality checks

```bash
echo "ASVs: $(grep -c '^>' 05_nonchimeric/ASVs.fasta)"
echo "OTUs: $(grep -c '^>' 06_otus/OTUs.fasta)"
```

- [x] OTU count should be **noticeably lower** than ASV count — that's clustering
      doing its job. If they're nearly equal at `--id 0.97`, your ASVs were
      already well separated (fine, just informative).
- [x] Confirm the OTU table's **column sums** match the ASV table's (no reads
      lost or double-counted in the remap).
- [x] Spot-check a large cluster: do its member ASVs make biological sense
      together, or did a too-low threshold merge distinct taxa?

## Choosing a threshold

| Marker | Common OTU threshold | Notes |
| ------ | -------------------- | ----- |
| COI | 97% (or SWARM `d=1`) | animal barcoding convention |
| 16S rRNA | 97% | classic bacterial OTU |
| ITS (fungi) | 97–98.5% | UNITE species hypotheses use dynamic thresholds |
| 18S | 97–99% | depends on group |

!!! note "Or skip the threshold entirely"
    SWARM with `-d 1 -f` sidesteps the threshold debate and is a strong default
    for denoised data. Reserve fixed-percentage clustering for when you need
    comparability with a specific historical dataset.

## Pitfalls

??? danger "Clustering away your abundance annotations"
    Greedy clustering and SWARM both rely on `;size=` to pick representatives.
    Carry abundances through with `--sizein --sizeout` (vsearch) / `-z` (SWARM).

??? danger "Forgetting to rebuild the table"
    The FASTA now has OTUs but your table still has ASV rows. Always collapse the
    count table to OTUs before downstream steps.

---

Next → [8 · Curation](curation/index.md).
