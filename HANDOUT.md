Handout for the Genome annotation workshop by Christoph Mayer, with support from Claude.
# Hands-on: Annotating a fungal genome with Tiberius

In this session you will predict the protein-coding genes of fission yeast
(*Schizosaccharomyces pombe*, 12.6 Mb, ~5,100 genes) with **Tiberius**, a
deep-learning gene finder, then check how good the predictions are and look
at them in a genome browser.

| Step | What you do | Time on a laptop |
|------|-------------|------------------|
| 0 | Set up the software (ideally before the workshop) | 10–20 min |
| 1 | Get the genome and the reference annotation | 1 min |
| 2 | Find repeats with Red | < 1 min |
| 3 | Run Tiberius on chromosome III | ~2–4 min |
| 4 | Evaluate the predictions against the reference | < 1 min |
| 5 | Look at genes in IGV | 15 min |
| 6 | Exercise: what bad masking does | ~3 min run |
| 7 | (Optional) Annotate the whole genome | ~10–15 min |

**You need:** Linux or macOS (on Windows use WSL2), conda/mamba
([Miniforge](https://github.com/conda-forge/miniforge)), ~4 GB free RAM,
~4 GB disk space. No GPU needed.

---

## 0. Setup

```bash
git clone https://github.com/cmayer/genome-annotation-workshop.git
cd genome-annotation-workshop
bash scripts/00_setup.sh
conda activate tiberius-workshop
```

This creates the conda environment `tiberius-workshop` (Python 3.12,
TensorFlow, Red, gffcompare, gffread, seqkit, samtools), clones Tiberius
into `tools/Tiberius` and downloads the pre-trained **fungi** model weights.
The last lines should be a table of available Tiberius models:

```
│ angiosperms │ chlorophyta │ diatoms │ fungi │ insecta │ mammalia_… │ vertebrates │
```

> **Which model?** You normally don't train Tiberius for your species: you
> pick the pre-trained model for your clade. Look at the details of the one we use:
> `python tools/Tiberius/tiberius.py --show_cfg --model_cfg fungi`
> Note `softmasking: False`. This model ignores whether bases are lowercase
> (repeat-masked). The mammalian models come in a version that *needs*
> softmasked input.

## 1. Get the data

```bash
bash scripts/01_get_data.sh
```

Downloads the genome and the official annotation from Ensembl Fungi and
writes to `data/`:

| File | Content |
|------|---------|
| `pombe_genome.fa` | the three nuclear chromosomes I, II, III |
| `pombe_chrIII.fa` | only chromosome III (2.45 Mb), our quick test case |
| `pombe_reference.gtf`, `pombe_reference_chrIII.gtf` | protein-coding genes of the reference annotation (5,125 / 920 genes) |

Have a look: `head data/pombe_reference_chrIII.gtf`. What feature types are
there? (`cut -f3 data/pombe_reference_chrIII.gtf | sort | uniq -c`)

## 2. Repeat masking

Repeats (transposons, low-complexity sequence) can look like genes and confuse
gene finders. Before annotating, people usually **softmask** repeats (turn
them into lowercase letters) so that tools can treat them specially.
We use **Red**, which finds repeats de novo from k-mer statistics:

```bash
bash scripts/02_mask_repeats.sh
```

Output in `results/masking/`: the softmasked genome, a BED file of repeats
(for IGV) and a hard-masked chromosome III (repeats replaced by `N`).

The script reports how much was masked:

```
I: 41.2% of 5,579,133 bp masked
II: 42.3% of 4,539,804 bp masked
III: 44.4% of 2,452,883 bp masked
coding bases masked by Red: 26.7% of 7,151,692
```

**Question:** *S. pombe* is known to have a very compact genome with only a few
percent repeats. Is 42% plausible? What does it mean that a quarter of all
*coding* bases were called "repeats"? Keep this in mind for exercise 6.

## 3. Run Tiberius

Start with chromosome III:

```bash
bash scripts/03_run_tiberius.sh data/pombe_chrIII.fa results/chrIII
```

The script runs:

```bash
python tools/Tiberius/tiberius.py \
    --genome data/pombe_chrIII.fa \
    --model_cfg fungi \
    --batch_size 4 \
    --out tiberius.gtf tiberius.gff3 \
    --protseq tiberius.proteins.faa \
    --codingseq tiberius.cds.fna
```

- `--model_cfg fungi`: the clade model (weights are downloaded automatically on first use)
- `--batch_size`: how many 100 kb windows are processed at once. 4 needs about
  3 GB RAM. If your laptop runs out of memory, use `BATCH_SIZE=1 bash scripts/03_run_tiberius.sh …`
  (~2.4 GB, about twice as slow).
- `--out` takes one or more files; the extension chooses the format (GTF / GFF3).
- `--protseq`, `--codingseq`: protein and CDS sequences of the predicted genes.

While it runs: Tiberius cuts the genome into overlapping windows, a neural
network (convolutional + LSTM layers) scores every base, and a hidden Markov
model layer turns the scores into consistent gene structures (start codon,
exons, introns with splice sites, stop codon). Both strands are predicted at once.

Explore the result:

```bash
cd results/chrIII
head -20 tiberius.gtf
awk '$3=="gene"' tiberius.gtf | wc -l           # number of genes
awk '$3=="intron"' tiberius.gtf | wc -l         # number of introns
seqkit stats tiberius.proteins.faa              # protein lengths
cd -
```

**Questions:** How many genes did Tiberius find on chromosome III (the
reference has 920)? What fraction of genes has at least one intron?
Does Tiberius predict UTRs or alternative transcripts?

## 4. How good is it? Evaluation with gffcompare

```bash
bash scripts/04_evaluate.sh results/chrIII/tiberius.gtf data/pombe_reference_chrIII.gtf
```

Tiberius predicts only the coding part (CDS) of genes, while the reference
also contains UTRs. The script therefore reduces both files to CDS before
comparing them (`scripts/cds_only.awk`). Expected result:

```
#-----------------| Sensitivity | Precision  |
        Base level:    98.9     |    98.4    |
        Exon level:    91.7     |    92.8    |
      Intron level:    92.2     |    93.1    |
Intron chain level:    86.0     |    85.2    |
  Transcript level:    90.1     |    91.4    |
       Locus level:    90.1     |    91.4    |
```

- **Sensitivity** = fraction of reference features that were predicted correctly
- **Precision** = fraction of predicted features that are correct
- **Transcript level** = *every* exon boundary of the gene is exactly right

Nine out of ten genes are predicted exactly, without any training on
*S. pombe* and without RNA-seq or protein evidence.

The script also counts gffcompare **class codes** per predicted transcript:
`=` exact match, `j` at least one different splice junction, `m`/`c`
retained intron / contained, `u` no reference gene nearby (a novel gene or a
false positive). Full list: <https://ccb.jhu.edu/software/stringtie/gffcompare.shtml>.

**Question:** Try the evaluation *without* the CDS step to see why it matters:

```bash
gffcompare -r data/pombe_reference_chrIII.gtf -o results/chrIII/raw results/chrIII/tiberius.gtf
sed -n '/Sensitivity/,/Locus/p' results/chrIII/raw.stats
```

## 5. Look at the genes in IGV

Use [IGV desktop](https://igv.org/doc/desktop/#DownloadPage/) or the web app
at <https://igv.org/app> (files stay on your computer).

1. *Genomes → Load Genome from File…* → `data/pombe_genome.fa`
   (web app: select both `pombe_genome.fa` and `pombe_genome.fa.fai`)
2. *File → Load from File…* (web app: *Tracks → Local File…*):
   - `data/pombe_reference_chrIII.gtf` (reference)
   - `results/chrIII/tiberius.gff3` (Tiberius)
   - `results/masking/pombe_genome.repeats.bed` (Red repeats)
3. Type these locations into the search box:

| Location | What you see |
|----------|--------------|
| `III:163000-165700` | *gem1*: 13 exons, predicted perfectly (`=`) |
| `III:200000-201100` | g72: one splice site differs from the reference (`j`) |
| `III:427300-428900` | g155: a reference intron is (partly) retained in the prediction (`m`) |
| `III:1844800-1846400` | SPCC1223.04c: a reference gene Tiberius missed |
| `III:6000-18000` | g1, g2: two identical-length predictions with no reference gene (`u`), near the telomere |

Look at the Red track: are the repeats really repeats? Are genes covered?

**Question:** For one of the disagreements, who is right? (Hint: zoom in to
the bases at the splice sites: introns usually start with GT and end with AG.)

## 6. Exercise: what bad masking does

Some pipelines replace repeats with `N` (hardmasking) before gene finding. Run
Tiberius on the chromosome III that was hard-masked with Red's mask:

```bash
bash scripts/03_run_tiberius.sh results/masking/pombe_chrIII.hardmasked.fa results/chrIII_hardmasked
bash scripts/04_evaluate.sh results/chrIII_hardmasked/tiberius.gtf data/pombe_reference_chrIII.gtf
```

Compare the transcript-level sensitivity with step 4 (expected: drop from about 90% to about 44%).
Load `results/chrIII_hardmasked/tiberius.gff3` into IGV next to the other tracks.

**Discussion:** When is masking useful, and how would you check that a repeat
library is sensible before using it? (For larger, repeat-rich genomes, the
usual route is RepeatModeler + RepeatMasker, plus a check of how many
coding bases were masked.)

## 7. (Optional) The whole genome

```bash
bash scripts/03_run_tiberius.sh data/pombe_genome.fa results/genome
bash scripts/04_evaluate.sh results/genome/tiberius.gtf data/pombe_reference.gtf
```

Takes about 10–15 minutes on a 4-core laptop and needs about 5.4 GB RAM
(with `BATCH_SIZE=1`: 4.5 GB, but more than twice as long). If you run out of time, the
instructor's results are in `precomputed/genome/`.

## Going further

- Other clades: `--model_cfg insecta`, `vertebrates`, `angiosperms`, `diatoms`,
  `chlorophyta`, `mammalia_softmasking_v2` (needs a softmasked genome).
- On a GPU server Tiberius is fast enough for large (mammalian) genomes; use
  `--singularity` to run it in the official container.
- Tiberius with RNA-seq and protein evidence: [Paludamentum](https://github.com/Gaius-Augustus/Paludamentum).
- Check completeness of the predicted proteome with BUSCO:
  `busco -i results/genome/tiberius.proteins.faa -m proteins -l fungi`.
- Tiberius paper: Gabriel et al. (2024) *Bioinformatics*,
  <https://doi.org/10.1093/bioinformatics/btae685>
