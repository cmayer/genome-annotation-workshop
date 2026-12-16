# Genome annotation workshop: Tiberius on fission yeast

Instructor notes. The participant handout is [HANDOUT.md](HANDOUT.md).

Participants annotate *Schizosaccharomyces pombe* (12.6 Mb) with the
deep-learning gene finder [Tiberius](https://github.com/Gaius-Augustus/Tiberius)
(v2.1.0, `fungi` model) on their own laptops, CPU only. They then mask repeats
with Red, evaluate against the Ensembl reference with gffcompare, and inspect
genes in IGV.

## Quick start for participants

```bash
git clone https://github.com/cmayer/genome-annotation-workshop.git
cd genome-annotation-workshop
bash scripts/00_setup.sh
conda activate tiberius-workshop
bash scripts/01_get_data.sh
```

Then follow [HANDOUT.md](HANDOUT.md).

## Layout

```
environment.yml          conda env: Python 3.12, Red, gffcompare, gffread, seqkit, samtools
requirements.txt         Python packages: TensorFlow (CPU), hidten, bricks2marble, ...
scripts/00_setup.sh      create env, clone Tiberius (pinned commit), download fungi weights
scripts/01_get_data.sh   download genome + annotation (Ensembl Fungi release 63) -> data/
scripts/02_mask_repeats.sh  Red softmasking, repeat BED, hard-masked chrIII -> results/masking/
scripts/03_run_tiberius.sh  run Tiberius:  <genome.fa> <outdir>   (BATCH_SIZE env var, default 4)
scripts/04_evaluate.sh   CDS-only gffcompare:  <prediction.gtf> <reference.gtf>
scripts/cds_only.awk     keeps transcripts, turns CDS into exons (reference has UTRs, Tiberius does not)
precomputed/             instructor results to hand out if a run fails
```

## Tested numbers (Linux, CPU only, 4 cores via `taskset`, `--batch_size 4`)

| Run | Wall time | Peak RAM | Transcript-level Sn / Pr |
|-----|-----------|----------|--------------------------|
| chrIII (2.45 Mb) | 1.9 min | 3.1 GB | 90.1 / 91.4 |
| chrIII, `--batch_size 1` | 4.1 min | 2.4 GB | (same) |
| chrIII, 16 cores, default batch size | 1.3 min | 9.4 GB | (same) |
| chrIII hard-masked with Red | 3.0 min | ~3 GB | 44.0 / 40.3 |
| whole genome (12.6 Mb) | 10.3 min | 5.4 GB | 89.6 / 92.4 |
| whole genome, `--batch_size 1` | 23.3 min | 4.5 GB | (same, 4,970 genes) |
| Red on whole genome | 8 s | 0.75 GB | |

Laptops are usually slower per core than this workstation, so plan with
roughly 1.5–2× these times. **Without `--batch_size`, Tiberius picks a batch
size that needed 9.4 GB RAM here**; always pass it on laptops.

## Things to know before the workshop

- **Ask participants to run `scripts/00_setup.sh` and `01_get_data.sh` at
  home.** The environment is ~2.5 GB (TensorFlow is most of it). On conference
  Wi-Fi with 20 people this will not work. Keep a USB stick with the
  `envs/.pkgs` cache, `data/raw/` and `tools/Tiberius/model_weights/` as a fallback.
- **No CUDA extras.** Tiberius' `pip install .[from_source]` and the
  `hidten[tensorflow]` / `bricks2marble[tf]` extras pull `tensorflow[and-cuda]`
  (~4 GB of NVIDIA libraries). `requirements.txt` installs plain `tensorflow`
  and the packages without extras, and Tiberius with `--no-deps`.
- **Harmless warnings** in the Tiberius log on CPU: `failed call to cuInit …
  CUDA_ERROR_NO_DEVICE` and `oneDNN supports DT_INT32 only on platforms with AVX-512`.
- **Weights location:** Tiberius looks for `tools/Tiberius/model_weights/fungi/`
  and downloads `fungi.tar.gz` there if it is missing.
- **Platforms:** tested on Linux x86_64 only. macOS should work (TensorFlow has
  arm64 wheels), but check that bioconda provides `red` and `gffcompare` for
  osx-arm64; if not, create the env with `CONDA_SUBDIR=osx-64`. Windows: WSL2.
- **Red overmasks *S. pombe*** (42% of the genome, 27% of coding bases). That is
  used deliberately in step 6 of the handout. The `fungi` model ignores
  softmasking, so it does not affect the main run.
- **Evaluate on CDS only.** Comparing Tiberius (CDS) directly to the Ensembl GTF
  (exons incl. UTRs) gives a misleading 48% transcript sensitivity instead of 90%.
  The handout lets participants see this themselves.

## Suggested schedule (~2.5 h)

| Time | Block |
|------|-------|
| 20 min | Intro: what is gene annotation; ab initio vs evidence-based; Tiberius architecture (CNN + LSTM + HMM layer), clade models |
| 10 min | Check setup (step 0–1), start masking (step 2) |
| 15 min | Run Tiberius on chrIII (step 3), discuss output formats while it runs |
| 20 min | Evaluation and metrics (step 4) |
| 30 min | IGV exploration (step 5) |
| 20 min | Masking exercise (step 6) + discussion |
| 15 min | Whole-genome run (step 7) / outlook: GPU, Singularity, Paludamentum, BUSCO |
| 20 min | Buffer for setup problems |

## Rebuilding the precomputed results

```bash
conda activate tiberius-workshop
bash scripts/01_get_data.sh && bash scripts/02_mask_repeats.sh
bash scripts/03_run_tiberius.sh data/pombe_chrIII.fa precomputed/chrIII
bash scripts/03_run_tiberius.sh data/pombe_genome.fa precomputed/genome
bash scripts/03_run_tiberius.sh results/masking/pombe_chrIII.hardmasked.fa precomputed/chrIII_hardmasked
```
