#!/usr/bin/env Rscript
# DADA2 denoising: primer-free reads -> ASVs.fasta + ASV_table.tsv
# Usage:
#   Rscript dada2_denoise.R --input 01_trimmed --output 04_denoised \
#       [--trunc-len-f 0 --trunc-len-r 0 --max-ee-f 2 --max-ee-r 2 --pool pseudo]
suppressMessages(library(dada2))

# --- minimal arg parsing ---------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
getopt <- function(flag, default) {
  i <- match(flag, args); if (is.na(i)) default else args[i + 1]
}
inDir   <- getopt("--input",  "01_trimmed")
outDir  <- getopt("--output", "04_denoised")
tlF     <- as.integer(getopt("--trunc-len-f", "0"))
tlR     <- as.integer(getopt("--trunc-len-r", "0"))
eeF     <- as.numeric(getopt("--max-ee-f", "2"))
eeR     <- as.numeric(getopt("--max-ee-r", "2"))
pool    <- getopt("--pool", "pseudo")
dir.create(file.path(outDir, "filtered"), showWarnings = FALSE, recursive = TRUE)

fwd <- sort(list.files(inDir, pattern = "_R1.fastq.gz$", full.names = TRUE))
rev <- sort(list.files(inDir, pattern = "_R2.fastq.gz$", full.names = TRUE))
sn  <- sub("_R1.fastq.gz$", "", basename(fwd))

filtF <- file.path(outDir, "filtered", paste0(sn, "_R1.fastq.gz"))
filtR <- file.path(outDir, "filtered", paste0(sn, "_R2.fastq.gz"))
names(filtF) <- names(filtR) <- sn

out <- filterAndTrim(fwd, filtF, rev, filtR,
                     truncLen = c(tlF, tlR), maxEE = c(eeF, eeR),
                     truncQ = 2, maxN = 0, rm.phix = TRUE,
                     compress = TRUE, multithread = TRUE)

errF <- learnErrors(filtF, multithread = TRUE)
errR <- learnErrors(filtR, multithread = TRUE)
dadaF <- dada(filtF, err = errF, pool = pool, multithread = TRUE)
dadaR <- dada(filtR, err = errR, pool = pool, multithread = TRUE)
merged <- mergePairs(dadaF, filtF, dadaR, filtR,
                     minOverlap = 12, maxMismatch = 0, verbose = TRUE)
seqtab <- makeSequenceTable(merged)
seqtab.nc <- removeBimeraDenovo(seqtab, method = "consensus",
                                multithread = TRUE, verbose = TRUE)

# --- write outputs ---------------------------------------------------------
seqs <- colnames(seqtab.nc)
ids  <- paste0("ASV", seq_along(seqs))
writeLines(as.vector(rbind(paste0(">", ids), seqs)),
           file.path(outDir, "ASVs.fasta"))
tab <- t(seqtab.nc); rownames(tab) <- ids
write.table(data.frame(ASV_ID = rownames(tab), tab, check.names = FALSE),
            file.path(outDir, "ASV_table.tsv"),
            sep = "\t", quote = FALSE, row.names = FALSE)

getN <- function(x) sum(getUniques(x))
track <- cbind(out, denoisedF = sapply(dadaF, getN),
               denoisedR = sapply(dadaR, getN),
               merged = sapply(merged, getN), nonchim = rowSums(seqtab.nc))
write.table(data.frame(sample = sn, track),
            file.path(outDir, "read_tracking.tsv"),
            sep = "\t", quote = FALSE, row.names = FALSE)
message("DADA2 done: ", length(ids), " ASVs -> ", outDir)
