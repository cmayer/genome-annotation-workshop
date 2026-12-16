#!/usr/bin/env bash
# Detect repeats de novo with Red and write
#   results/masking/pombe_genome.softmasked.fa   (repeats in lowercase)
#   results/masking/pombe_genome.repeats.bed     (repeat track for IGV)
#   results/masking/pombe_chrIII.hardmasked.fa   (repeats replaced by N; for exercise 3)
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=results/masking
mkdir -p $OUT/red_in $OUT/red_msk $OUT/red_rpt
ln -sf ../../../data/pombe_genome.fa $OUT/red_in/pombe_genome.fa   # Red reads all *.fa in a directory

Red -gnm $OUT/red_in -msk $OUT/red_msk -rpt $OUT/red_rpt -frm 2 | tee $OUT/red.log

seqkit seq -w 60 $OUT/red_msk/pombe_genome.msk > $OUT/pombe_genome.softmasked.fa
cut -f1-3 $OUT/red_rpt/pombe_genome.bed > $OUT/pombe_genome.repeats.bed
seqkit grep -p III $OUT/pombe_genome.softmasked.fa \
    | seqkit replace -s -p '[acgtn]' -r 'N' > $OUT/pombe_chrIII.hardmasked.fa

# How much of each chromosome, and how much of the *coding* sequence, did Red
# mask (lowercase)?  For a good repeat mask the coding fraction should be ~0.
awk -f scripts/cds_only.awk data/pombe_reference.gtf \
    | awk -F'\t' '$3=="exon"{print $1"\t"$4-1"\t"$5}' | sort -k1,1 -k2,2n > $OUT/cds.bed
python3 - "$OUT" <<'PY'
import sys
out = sys.argv[1]
seqs, name = {}, None
for line in open(f"{out}/pombe_genome.softmasked.fa"):
    if line.startswith(">"): name = line[1:].split()[0]; seqs[name] = []
    else: seqs[name].append(line.strip())
seqs = {k: "".join(v) for k, v in seqs.items()}
covered = {k: bytearray(len(v)) for k, v in seqs.items()}
for line in open(f"{out}/cds.bed"):
    c, s, e = line.split(); covered[c][int(s):int(e)] = b"\1" * (int(e) - int(s))
for c, s in seqs.items():
    print(f"{c}: {100*sum(b.islower() for b in s)/len(s):.1f}% of {len(s):,} bp masked")
cds = masked = 0
for c, s in seqs.items():
    for flag, base in zip(covered[c], s):
        if flag: cds += 1; masked += base.islower()
print(f"coding bases masked by Red: {100*masked/cds:.1f}% of {cds:,}")
PY
