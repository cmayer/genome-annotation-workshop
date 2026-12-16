#!/usr/bin/env bash
# Download the fission yeast (Schizosaccharomyces pombe) genome and its
# reference annotation from Ensembl Fungi and prepare the workshop files.
set -euo pipefail
cd "$(dirname "$0")/.."

ENSEMBL=https://ftp.ensemblgenomes.ebi.ac.uk/pub/fungi/release-63
GENOME=Schizosaccharomyces_pombe.ASM294v2.dna.toplevel.fa.gz
ANNOT=Schizosaccharomyces_pombe.ASM294v2.63.gtf.gz

mkdir -p data/raw
[ -s data/raw/$GENOME ] || curl -L -o data/raw/$GENOME $ENSEMBL/fasta/schizosaccharomyces_pombe/dna/$GENOME
[ -s data/raw/$ANNOT ]  || curl -L -o data/raw/$ANNOT  $ENSEMBL/gtf/schizosaccharomyces_pombe/$ANNOT

# Nuclear chromosomes only (drop mitochondrion and small extra contigs),
# with short sequence names (">I" instead of ">I dna:chromosome ...").
seqkit grep -p I -p II -p III data/raw/$GENOME | seqkit replace -p '\s.*' -r '' \
    | seqkit seq -w 60 > data/pombe_genome.fa
seqkit grep -p III data/pombe_genome.fa > data/pombe_chrIII.fa
samtools faidx data/pombe_genome.fa
samtools faidx data/pombe_chrIII.fa

# Reference: protein-coding genes only (Tiberius predicts only those).
zcat data/raw/$ANNOT \
    | awk -F'\t' '!/^#/ && ($1=="I"||$1=="II"||$1=="III") && /(gene|transcript)_biotype "protein_coding"/' \
    > data/pombe_reference.gtf
awk -F'\t' '$1=="III"' data/pombe_reference.gtf > data/pombe_reference_chrIII.gtf

seqkit stats data/pombe_genome.fa data/pombe_chrIII.fa
echo "protein-coding reference genes: $(awk '$3=="gene"' data/pombe_reference.gtf | wc -l)" \
     "(chrIII: $(awk '$3=="gene"' data/pombe_reference_chrIII.gtf | wc -l))"
