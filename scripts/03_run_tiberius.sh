#!/usr/bin/env bash
# Run Tiberius (fungi model) on a genome FASTA.
#   bash scripts/03_run_tiberius.sh data/pombe_chrIII.fa results/chrIII
#   bash scripts/03_run_tiberius.sh data/pombe_genome.fa results/genome
# Environment variables:
#   BATCH_SIZE  sub-sequences per batch; 4 needs ~3 GB RAM, 1 needs ~2.4 GB (default 4)
set -euo pipefail
GENOME=$(realpath "$1")
OUT=$2
BATCH_SIZE=${BATCH_SIZE:-4}
TIBERIUS=$(realpath "$(dirname "$0")/../tools/Tiberius/tiberius.py")

mkdir -p "$OUT"
cd "$OUT"
python "$TIBERIUS" \
    --genome "$GENOME" \
    --model_cfg fungi \
    --batch_size "$BATCH_SIZE" \
    --out tiberius.gtf tiberius.gff3 \
    --protseq tiberius.proteins.faa \
    --codingseq tiberius.cds.fna \
    2>&1 | tee tiberius.log

echo "genes predicted: $(awk '$3=="gene"' tiberius.gtf | wc -l)"
