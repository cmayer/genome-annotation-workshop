# Turn a GTF into a CDS-only GTF for gffcompare: keep transcript lines
# and re-label CDS features as exons (drops UTRs and stop codons).
BEGIN { FS = OFS = "\t" }
/^#/ { next }
$3 == "transcript" { print; next }
$3 == "CDS" { $3 = "exon"; print }
