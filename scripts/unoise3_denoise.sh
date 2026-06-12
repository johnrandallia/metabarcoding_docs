#!/usr/bin/env bash
# UNOISE3 denoising via vsearch: primer-free reads -> ASVs.fasta + ASV_table.tsv
# Usage:  unoise3_denoise.sh <input_dir> <output_dir>
set -euo pipefail
IN=${1:-01_trimmed}
OUT=${2:-04_denoised}
THREADS=${THREADS:-4}
MINSIZE=${MINSIZE:-8}
ALPHA=${ALPHA:-2.0}
mkdir -p "$OUT"

: > "$OUT/all.filtered.fasta"
for r1 in "$IN"/*_R1.fastq.gz; do
  r2=${r1/_R1/_R2}
  s=$(basename "$r1" _R1.fastq.gz)
  vsearch --fastq_mergepairs "$r1" --reverse "$r2" \
          --fastq_minovlen 12 --fastq_maxdiffs 10 --threads "$THREADS" \
          --fastqout - 2>> "$OUT/merge.log" \
  | vsearch --fastq_filter - --fastq_maxee 1.0 --fastq_minlen 100 --fastq_maxns 0 \
            --relabel "${s}." --fasta_width 0 --fastaout - 2>> "$OUT/filter.log" \
  >> "$OUT/all.filtered.fasta"
done

vsearch --derep_fulllength "$OUT/all.filtered.fasta" \
        --sizein --sizeout --fasta_width 0 \
        --output "$OUT/derep.fasta" 2>> "$OUT/derep.log"

vsearch --cluster_unoise "$OUT/derep.fasta" \
        --minsize "$MINSIZE" --unoise_alpha "$ALPHA" \
        --sizein --sizeout --fasta_width 0 \
        --centroids "$OUT/zotus.raw.fasta" 2>> "$OUT/unoise.log"

vsearch --uchime3_denovo "$OUT/zotus.raw.fasta" \
        --sizein --fasta_width 0 \
        --nonchimeras "$OUT/zotus.nc.fasta" 2>> "$OUT/uchime.log"

vsearch --sortbysize "$OUT/zotus.nc.fasta" --sizein --sizeout \
        --relabel ASV --fasta_width 0 --output "$OUT/ASVs.fasta" 2>/dev/null

vsearch --usearch_global "$OUT/all.filtered.fasta" --db "$OUT/ASVs.fasta" \
        --id 0.97 --strand plus --threads "$THREADS" \
        --otutabout "$OUT/ASV_table.tsv" 2>> "$OUT/maptable.log"
sed -i '1s/^#OTU ID/ASV_ID/' "$OUT/ASV_table.tsv"

echo "UNOISE3 done: $(grep -c '^>' "$OUT/ASVs.fasta") ASVs -> $OUT"
