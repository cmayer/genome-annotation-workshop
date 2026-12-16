#!/usr/bin/env bash
# Compare a Tiberius prediction with the reference annotation (coding parts only).
#   bash scripts/04_evaluate.sh results/chrIII/tiberius.gtf data/pombe_reference_chrIII.gtf
set -euo pipefail
PRED=$1
REF=$2
DIR=$(dirname "$PRED")
AWK=$(dirname "$0")/cds_only.awk

# The reference has UTRs, Tiberius predicts CDS only -> compare CDS with CDS.
awk -f "$AWK" "$REF"  > "$DIR/reference.cds.gtf"
awk -f "$AWK" "$PRED" > "$DIR/prediction.cds.gtf"

gffcompare -r "$DIR/reference.cds.gtf" -o "$DIR/gffcmp" "$DIR/prediction.cds.gtf" > /dev/null
sed -n '/Query mRNAs/,/Novel loci/p' "$DIR/gffcmp.stats"

# Class codes per predicted transcript (=: exact match, c: contained, j: different
# splicing, u: no reference gene nearby, ...). See the gffcompare manual.
echo; echo "class codes of predicted transcripts:"
awk 'NR>1{print $3}' "$DIR/gffcmp.prediction.cds.gtf.tmap" | sort | uniq -c | sort -rn
