#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# End-to-end smoke test for the metabarcoding pipeline.
#
#   Path exercised:  cutadapt -> vsearch(merge/filter/derep) -> UNOISE3
#                    -> uchime3 -> MUMU
#
# If tests/data/reads/ is empty, a tiny synthetic dataset is generated so the
# test runs immediately after a fresh clone. Run with:  pixi run test
# ---------------------------------------------------------------------------
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="$HERE/data"
READS="$DATA/reads"
WORK="$(mktemp -d)"
if [ "${KEEP_WORK:-0}" != "1" ]; then trap 'rm -rf "$WORK"' EXIT; fi

THREADS="${THREADS:-2}"
FWD="GGWACWGGWTGAACWGTWTAYCCYCC"      # example COI forward primer
REV="TANACYTCNGGRTGNCCRAARAAYCA"      # example COI reverse primer

echo "▶ workspace: $WORK"

# ---------------------------------------------------------------------------
# 0. Generate synthetic data if none is present
# ---------------------------------------------------------------------------
if [ -z "$(ls -A "$READS"/*_R1.fastq.gz 2>/dev/null || true)" ]; then
  echo "▶ no bundled reads found — generating a synthetic dataset (ephemeral)"
  READS="$WORK/reads"          # generate into the temp workspace, never the repo
  mkdir -p "$READS"
  python3 "$HERE/make_synthetic_reads.py" --out "$READS" \
          --forward "$FWD" --reverse "$REV"
fi

# ---------------------------------------------------------------------------
# 1. Primer removal
# ---------------------------------------------------------------------------
echo "▶ 1/5 cutadapt — primer removal"
mkdir -p "$WORK/01_trimmed"
for r1 in "$READS"/*_R1.fastq.gz; do
  r2="${r1/_R1/_R2}"
  s="$(basename "$r1" _R1.fastq.gz)"
  cutadapt -g "$FWD" -G "$REV" --discard-untrimmed --minimum-length 1 \
           -j "$THREADS" \
           -o "$WORK/01_trimmed/${s}_R1.fastq.gz" \
           -p "$WORK/01_trimmed/${s}_R2.fastq.gz" \
           "$r1" "$r2" > "$WORK/01_trimmed/${s}.log" 2>&1
done

# ---------------------------------------------------------------------------
# 2-4. Merge + filter + dereplicate + UNOISE3 denoise + chimera removal
# ---------------------------------------------------------------------------
echo "▶ 2/5 vsearch — merge, filter, dereplicate"
mkdir -p "$WORK/04_denoised"
: > "$WORK/04_denoised/all.filtered.fasta"
for r1 in "$WORK/01_trimmed"/*_R1.fastq.gz; do
  r2="${r1/_R1/_R2}"
  s="$(basename "$r1" _R1.fastq.gz)"
  vsearch --fastq_mergepairs "$r1" --reverse "$r2" \
          --fastq_minovlen 12 --fastq_maxdiffs 10 --threads "$THREADS" \
          --fastqout - 2>/dev/null \
  | vsearch --fastq_filter - --fastq_maxee 1.0 --fastq_minlen 50 --fastq_maxns 0 \
            --relabel "${s}." --fasta_width 0 --fastaout - 2>/dev/null \
  >> "$WORK/04_denoised/all.filtered.fasta"
done

vsearch --derep_fulllength "$WORK/04_denoised/all.filtered.fasta" \
        --sizein --sizeout --fasta_width 0 \
        --output "$WORK/04_denoised/derep.fasta" 2>/dev/null

echo "▶ 3/5 vsearch — UNOISE3 denoising"
vsearch --cluster_unoise "$WORK/04_denoised/derep.fasta" \
        --minsize 2 --unoise_alpha 2.0 --sizein --sizeout --fasta_width 0 \
        --centroids "$WORK/04_denoised/zotus.fasta" 2>/dev/null

echo "▶ 4/5 vsearch — chimera removal"
vsearch --uchime3_denovo "$WORK/04_denoised/zotus.fasta" \
        --sizein --fasta_width 0 \
        --nonchimeras "$WORK/05_asvs.fasta" 2>/dev/null
vsearch --sortbysize "$WORK/05_asvs.fasta" --sizein --sizeout \
        --relabel ASV --fasta_width 0 \
        --output "$WORK/ASVs.fasta" 2>/dev/null

vsearch --usearch_global "$WORK/04_denoised/all.filtered.fasta" \
        --db "$WORK/ASVs.fasta" --id 0.97 --strand plus --threads "$THREADS" \
        --otutabout "$WORK/ASV_table.tsv" 2>/dev/null

# normalise header of the table to a plain ID column for MUMU
sed -i '1s/^#OTU ID/ASV_ID/' "$WORK/ASV_table.tsv"

# ---------------------------------------------------------------------------
# 5. MUMU curation
# ---------------------------------------------------------------------------
echo "▶ 5/5 mumu — curation"
# strip size annotations so FASTA IDs == table IDs
seqkit replace -p ';size=.*' -r '' "$WORK/ASVs.fasta" > "$WORK/ASVs.clean.fasta"
vsearch --usearch_global "$WORK/ASVs.clean.fasta" --db "$WORK/ASVs.clean.fasta" \
        --self --id 0.84 --iddef 1 --userfields query+target+id \
        --maxaccepts 0 --query_cov 0.9 --threads "$THREADS" \
        --userout "$WORK/match_list.txt" 2>/dev/null
# match list may be empty on a tiny dataset; mumu handles that fine
touch "$WORK/match_list.txt"
mumu --otu_table "$WORK/ASV_table.tsv" \
     --match_list "$WORK/match_list.txt" \
     --new_otu_table "$WORK/curated_table.tsv" \
     --log "$WORK/mumu.log" 2>/dev/null || {
       echo "❌ mumu failed"; exit 1; }

# ---------------------------------------------------------------------------
# Assertions
# ---------------------------------------------------------------------------
echo "▶ checking outputs"
fail() { echo "❌ $1"; exit 1; }

[ -s "$WORK/ASVs.fasta" ]          || fail "no ASV FASTA produced"
[ -s "$WORK/ASV_table.tsv" ]       || fail "no ASV table produced"
[ -s "$WORK/curated_table.tsv" ]   || fail "MUMU produced no curated table"

n_asv=$(grep -c '^>' "$WORK/ASVs.fasta")
[ "$n_asv" -ge 1 ] || fail "expected at least 1 ASV, got $n_asv"

# FASTA IDs and table IDs must agree
grep '^>' "$WORK/ASVs.clean.fasta" | sed 's/^>//' | sort > "$WORK/fa.ids"
tail -n +2 "$WORK/ASV_table.tsv" | cut -f1 | sort > "$WORK/tab.ids"
diff -q "$WORK/fa.ids" "$WORK/tab.ids" >/dev/null \
  || fail "FASTA and table feature IDs disagree"

# read counts conserved across MUMU (sum of all cells before == after)
sum() { awk 'NR>1{for(i=2;i<=NF;i++)s+=$i} END{print s+0}' "$1"; }
before=$(sum "$WORK/ASV_table.tsv"); after=$(sum "$WORK/curated_table.tsv")
[ "$before" = "$after" ] || fail "MUMU did not conserve reads ($before != $after)"

echo "✅ Smoke test passed — $n_asv ASVs, FASTA/table in sync, reads conserved"
