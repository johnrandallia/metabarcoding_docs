# Parameter reference

A single-page lookup of the parameters that meaningfully change your results,
grouped by step, with sensible starting values. **These are starting points, not
universal truths** — validate against your [mock and blanks](../pipeline/raw-data.md).

!!! tip "How to read this"
    "Typical" = a defensible default for Illumina amplicon data. "Lever" notes
    which direction to move it and what you trade off. Links go to the full
    discussion on each step page.

## Primer removal — [cutadapt](../pipeline/primer-removal.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `-g` / `-G` | your primers | the actual sequences, 5′→3′, with IUPAC codes |
| `--discard-untrimmed` | on | keep on — drops off-target/wrong-orientation reads |
| `-e` (error rate) | `0.1` | ↑ to keep more reads with degenerate primers (risks false matches) |
| `--minimum-length` | `1` | set to your minimum biological length |

## Quality filtering — [DADA2](../pipeline/quality-filtering.md#dada2-path) / [vsearch](../pipeline/quality-filtering.md#unoise3-vsearch-path)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `truncLen` (DADA2) | from quality profiles | ↑ keeps more overlap; ↓ drops bad tails. Keep `R1+R2 ≥ amplicon+12` |
| `maxEE` (DADA2) | `c(2, 2)` | ↑ keeps more (noisier) reads; loosen R2 first |
| `--fastq_maxee` (vsearch, merged) | `1.0` | stricter than DADA2 because it's the whole amplicon |
| `truncQ` | `2` | first base ≤ this quality truncates the read |
| `maxN` | `0` | DADA2 requires 0 |

## Tag-jump filtering — [UNCROSS2-style](../pipeline/quality-filtering.md#tag-jump-filtering)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `f` | `0.01` | ↑ (e.g. `0.03`) for high-multiplex NovaSeq; validate with blanks |
| `p` | `1` | shape of the threshold curve |

## Read merging — [vsearch](../pipeline/read-merging.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `--fastq_minovlen` | `12` | ↑ for more confident merges; too high drops long amplicons |
| `--fastq_maxdiffs` | `10` | mismatches tolerated in the overlap |
| `--fastq_allowmergestagger` | on for read-through | for amplicons shorter than the read |

## Denoising — [DADA2](../pipeline/denoising/dada2.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `pool` | `"pseudo"` | `TRUE` = most sensitive/slowest; `FALSE` = fastest |
| `OMEGA_A` | `1e-40` | ↓ = more conservative ASV calling |
| `minOverlap` / `maxMismatch` (merge) | `12` / `0` | merge stringency |

## Denoising — [UNOISE3](../pipeline/denoising/unoise3.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `--minsize` | `8` | ↓ recovers rarer variants but admits more noise |
| `--unoise_alpha` | `2.0` | ↓ merges more aggressively |
| `--id` (map back) | `1.0` for exact zOTU counts | `0.97` behaves more like OTUs |

## Chimera filtering — [vsearch](../pipeline/chimera-filtering.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| method | `uchime3_denovo` (size-annotated) | `uchime_denovo` for plain input |
| `--abskew` | `16` (uchime3) / `2` (uchime) | parent:chimera abundance ratio |
| `--db` (reference) | curated, chimera-free | only as a supplement to de novo |

## Clustering — [vsearch](../pipeline/clustering.md) / SWARM

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `--id` (vsearch) | `0.97` | ↑ finer OTUs; marker-dependent |
| `-d` (SWARM) | `1` | threshold-free linking distance |
| `-f` (SWARM) | on | fastidious mode bridges light gaps |

## Curation — [MUMU](../pipeline/curation/mumu.md)

| Parameter | Default | Lever |
| --------- | ------- | ----- |
| `--minimum_match` | `84` | ↑ (e.g. `95`) stricter; must be ≤ match-list `--id` |
| `--minimum_ratio` | `1` | ↑ more conservative merging |
| `--minimum_ratio_type` | `min` | `avg` merges more |
| `--minimum_relative_cooccurence` | `0.95` | ↓ merges more daughters |

## Curation — [metaMATE](../pipeline/curation/metamate.md)

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `-s` (genetic code) | `5` (invert. mito) | must match your taxon |
| `--expectedlength` | your amplicon bp | drives length + frame checks |
| `--percentvar` | `0` | tolerance for length variation |
| `-d` (divergence) | tool default | controls clade binning |
| chosen result index | from `_results.csv` | balances precision vs recall |

## Taxonomy — [BLAST](../pipeline/taxonomy.md) / SINTAX

| Parameter | Typical | Lever |
| --------- | ------- | ----- |
| `-perc_identity` (BLAST) | `80` | floor; LCA refines |
| `-max_target_seqs` | `≥10` | not "best N" — keep generous, select in LCA |
| `--sintax_cutoff` | `0.8` | bootstrap to keep a rank |
| LCA `--top-pct` | `2`% | bitscore window for top hits |
