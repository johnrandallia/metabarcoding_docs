<span class="step-pill">STEP 8 · OPTION A</span>

# Curation with MUMU

[**MUMU**](https://github.com/frederic-mahe/mumu) is a fast **C++
reimplementation of [LULU](https://github.com/tobiasgf/lulu)** for post-clustering
curation. We recommend it over the original R package: it's **much faster**, fixes
a merging bug present in LULU, and runs as a single self-contained binary that
[pixi installs for you](../../getting-started/installation.md).

## The idea

Real biological features and their error satellites have a tell-tale relationship.
If feature **B** (a "daughter") is:

1. **similar enough** to a more abundant feature **A** (a "parent"), and
2. **co-occurs** with A across samples (wherever B is found, A is found, and more
   abundantly),

then B is almost certainly an error variant of A and should be **merged into** it.
MUMU formalises this with three thresholds: minimum **similarity**, minimum
**abundance ratio** of parent to daughter, and minimum **relative co-occurrence**.

!!! success "MUMU vs LULU"
    MUMU reproduces LULU's logic but is dramatically faster, parallelised, and
    corrects a bug that prevented some valid merges — so it tends to merge a few
    percent more than LULU. Pass `--legacy` if you need bit-for-bit LULU
    behaviour for comparison.

## Inputs

MUMU needs exactly two files:

1. **OTU/ASV table** — tab-separated, first column = feature ID, remaining columns
   = per-sample counts (your `ASV_table.tsv` from upstream).
2. **Match list** — every pair of features above a similarity floor, as
   `query  target  percent_identity`. You generate this with vsearch.

### Build the match list

```bash
mkdir -p 07_curated
vsearch --usearch_global 05_nonchimeric/ASVs.fasta \
  --db   05_nonchimeric/ASVs.fasta \
  --self \
  --id 0.84 \
  --iddef 1 \
  --userfields query+target+id \
  --maxaccepts 0 --maxrejects 32 \
  --query_cov 0.9 \
  --userout 07_curated/match_list.txt \
  --threads 4
```

| Flag | Meaning | Why |
| ---- | ------- | --- |
| `--self` | exclude a sequence matching itself | only inter-feature pairs |
| `--id 0.84` | report pairs ≥ 84% identical | matches MUMU's default `--minimum_match` |
| `--iddef 1` | identity = matches / alignment columns | the definition MUMU expects |
| `--maxaccepts 0` | don't stop at the first hits | get *all* qualifying pairs |
| `--query_cov 0.9` | require 90% query coverage | avoid spurious short matches |

## Run MUMU

```bash
mumu \
  --otu_table     05_nonchimeric/ASV_table.tsv \
  --match_list    07_curated/match_list.txt \
  --new_otu_table 07_curated/curated_table.tsv \
  --log           07_curated/mumu.log \
  --threads 4
```

## Parameters that matter

These mirror LULU's defaults; tune them with `mumu --help`.

| Flag | Meaning | Default | Guidance |
| ---- | ------- | ------- | -------- |
| `--minimum_match` | min % identity for a daughter–parent pair | `84` | raise (e.g. `95`) for stricter, marker-dependent merging; **must be ≤ the `--id` you used for the match list** |
| `--minimum_ratio` | min parent:daughter abundance ratio to merge | `1` | higher = more conservative |
| `--minimum_ratio_type` | use `min` or `avg` ratio across samples | `min` | `min` (default) is stricter; `avg` merges more |
| `--minimum_relative_cooccurence` | fraction of daughter's presences that must co-occur with the parent | `0.95` | `0.95` means "the daughter appears almost only where the parent does" |
| `--threads` | parallelism | `1` | set to your core count |
| `--legacy` | reproduce original LULU results exactly | off | for benchmarking against LULU |

!!! warning "Keep `--minimum_match` ≤ the match-list `--id`"
    MUMU can only consider pairs that exist in the match list. If you build the
    list at `--id 0.84` but set `--minimum_match 95`, you simply filter the same
    list — fine. But if you set `--minimum_match 90` while building the list at
    `--id 0.95`, you've silently lost all 90–95% pairs. Build the list at the
    **lowest** identity you might use.

## Output

```
07_curated/
├── curated_table.tsv     feature × sample table, daughters merged into parents
├── match_list.txt        the pairwise matches MUMU consumed
└── mumu.log              per-feature fate: merged-into / kept, with the stats
```

The `mumu.log` records, for every feature, whether it was kept or merged and into
which parent — your audit trail. The curated table has **fewer rows** than the
input (merged daughters are gone; their counts added to their parent).

### Sync the FASTA to the curated table

MUMU curates the table but not the FASTA. Keep only representative sequences that
survived:

```bash
cut -f1 07_curated/curated_table.tsv | tail -n +2 > 07_curated/keep.ids
seqkit grep -f 07_curated/keep.ids 05_nonchimeric/ASVs.fasta \
  > 07_curated/curated.fasta
```

## Quality checks

```bash
echo "before: $(( $(wc -l < 05_nonchimeric/ASV_table.tsv) - 1 )) features"
echo "after:  $(( $(wc -l < 07_curated/curated_table.tsv) - 1 )) features"
```

- [x] The feature count drops; **total reads are conserved** (merging moves
      counts, never deletes them). Verify column sums are unchanged:
      ```bash
      # column totals before vs after should match
      awk 'NR>1{for(i=2;i<=NF;i++)s[i]+=$i} END{for(i in s)printf "%s ",s[i]}' 05_nonchimeric/ASV_table.tsv
      awk 'NR>1{for(i=2;i<=NF;i++)s[i]+=$i} END{for(i in s)printf "%s ",s[i]}' 07_curated/curated_table.tsv
      ```
- [x] Skim `mumu.log` for a few merges and confirm the daughter was rare and the
      parent abundant and co-occurring — sanity, not surprise.
- [x] If almost nothing merged, your `--minimum_match` may be too high or the
      match list too sparse (was it built at a low enough `--id`?).

## Pitfalls

??? danger "Match list and table feature IDs don't match"
    The IDs in `match_list.txt` (from the FASTA) must be identical to the first
    column of the table. If denoising relabelled sequences (`ASV1…`) but the table
    kept hashes, MUMU silently merges nothing. Relabel consistently upstream.

??? danger "Abundance annotations leaking into IDs"
    Strip `;size=NNN` suffixes from FASTA headers before building the match list,
    or the match-list IDs won't equal the table IDs. `seqkit replace -p ';.*'`.

??? danger "Expecting MUMU to remove pseudogenes"
    MUMU merges abundance/co-occurrence satellites; it has no concept of reading
    frame. For NUMTs/pseudogenes in COI, use [metaMATE](metamate.md) — ideally
    *before* MUMU.

---

Next → [9 · Taxonomy](../taxonomy.md).
