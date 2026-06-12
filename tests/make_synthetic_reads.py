#!/usr/bin/env python3
"""Generate a tiny synthetic paired-end amplicon dataset for the smoke test.

Creates a handful of samples (including a near-empty blank), each with a few
"true" amplicons plus low-level sequencing error, primers attached, written as
gzipped R1/R2 FASTQ. Deterministic (fixed seed) so the test is reproducible.
"""
import argparse
import gzip
import os
import random

COMPLEMENT = str.maketrans("ACGTN", "TGCAN")

# IUPAC degenerate base -> the concrete bases it stands for
IUPAC = {
    "A": "A", "C": "C", "G": "G", "T": "T",
    "R": "AG", "Y": "CT", "S": "GC", "W": "AT", "K": "GT", "M": "AC",
    "B": "CGT", "D": "AGT", "H": "ACT", "V": "ACG", "N": "ACGT",
}


def revcomp(s: str) -> str:
    return s.translate(COMPLEMENT)[::-1]


def instantiate(primer: str, rng: random.Random) -> str:
    """Resolve a degenerate IUPAC primer to a concrete ACGT sequence, as a real
    sequencer would emit it (so cutadapt's IUPAC matching can find it)."""
    return "".join(rng.choice(IUPAC.get(b, "ACGT")) for b in primer.upper())


def random_seq(n: int, rng: random.Random) -> str:
    return "".join(rng.choice("ACGT") for _ in range(n))


def mutate(s: str, rate: float, rng: random.Random) -> str:
    out = []
    for b in s:
        if rng.random() < rate:
            out.append(rng.choice([x for x in "ACGT" if x != b]))
        else:
            out.append(b)
    return "".join(out)


def write_fastq(path, records):
    with gzip.open(path, "wt") as fh:
        for name, seq, qual in records:
            fh.write(f"@{name}\n{seq}\n+\n{qual}\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="output reads directory")
    ap.add_argument("--forward", required=True, help="forward primer")
    ap.add_argument("--reverse", required=True, help="reverse primer")
    ap.add_argument("--amplicon-len", type=int, default=180)
    ap.add_argument("--read-len", type=int, default=150)
    ap.add_argument("--n-true", type=int, default=6, help="distinct true amplicons")
    ap.add_argument("--depth", type=int, default=300, help="reads/sample")
    args = ap.parse_args()

    rng = random.Random(42)
    os.makedirs(args.out, exist_ok=True)

    # concrete (non-degenerate) primer sequences, as a real run would produce
    fwd_primer = instantiate(args.forward, rng)
    rev_primer = instantiate(args.reverse, rng)

    # a small set of "true" biological amplicons shared across samples
    true_amplicons = [random_seq(args.amplicon_len, rng) for _ in range(args.n_true)]

    samples = {
        "S01": [0.45, 0.30, 0.15, 0.05, 0.03, 0.02],
        "S02": [0.10, 0.10, 0.40, 0.30, 0.05, 0.05],
        "S03": [0.30, 0.05, 0.05, 0.05, 0.30, 0.25],
        "BLANK": None,  # near-empty negative control
    }

    qual = "I" * args.read_len  # uniform high quality (Q40)

    for sample, weights in samples.items():
        r1, r2 = [], []
        depth = 5 if weights is None else args.depth
        for i in range(depth):
            if weights is None:
                amp = random_seq(args.amplicon_len, rng)  # contamination noise
            else:
                amp = rng.choices(true_amplicons, weights=weights, k=1)[0]
            amp = mutate(amp, 0.002, rng)                 # sequencing error
            fwd_read = (fwd_primer + amp)[: args.read_len]
            rev_read = revcomp(amp)[: args.read_len - len(rev_primer)]
            rev_read = (rev_primer + rev_read)[: args.read_len]
            name = f"{sample}:{i}"
            r1.append((f"{name} 1:N:0", fwd_read, qual[: len(fwd_read)]))
            r2.append((f"{name} 2:N:0", rev_read, qual[: len(rev_read)]))
        write_fastq(os.path.join(args.out, f"{sample}_R1.fastq.gz"), r1)
        write_fastq(os.path.join(args.out, f"{sample}_R2.fastq.gz"), r2)
        print(f"  wrote {sample}: {depth} read pairs")


if __name__ == "__main__":
    main()
