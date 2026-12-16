#!/usr/bin/env bash
# Install everything needed for the workshop (CPU only, no GPU required).
#   bash scripts/00_setup.sh
# Afterwards:  conda activate tiberius-workshop
set -euo pipefail
cd "$(dirname "$0")/.."

TIBERIUS_COMMIT=58f0e287181c7652b9b77ab62dc4ee8d7a2ff9bf   # Tiberius 2.1.0, tested
FUNGI_WEIGHTS=https://bioinf.uni-greifswald.de/bioinf/tiberius/models/fungi.tar.gz

# 1) conda environment (Python 3.12, Red, gffcompare, ...)
CONDA=$(command -v mamba || command -v conda)
if ! conda env list | grep -q '^tiberius-workshop '; then
    "$CONDA" env create -f environment.yml
fi

# 2) Python packages incl. TensorFlow. Separate step so pip shows its progress;
#    safe to re-run if the download was interrupted.
echo "Installing TensorFlow and other Python packages (~1 GB download, may take a while) ..."
conda run -n tiberius-workshop --no-capture-output python -m pip install -r requirements.txt

# 3) Tiberius source code (the repository must be cloned; pip alone is not enough)
if [ ! -d tools/Tiberius ]; then
    git clone https://github.com/Gaius-Augustus/Tiberius tools/Tiberius
    git -C tools/Tiberius checkout -q "$TIBERIUS_COMMIT"
fi
# --no-deps: dependencies come from requirements.txt (avoids the CUDA download)
conda run -n tiberius-workshop pip install --no-deps -e tools/Tiberius

# 4) Pre-download the fungi model weights (~30 MB). Tiberius would otherwise
#    fetch them on first use; doing it now avoids a slow conference Wi-Fi.
mkdir -p tools/Tiberius/model_weights
if [ ! -d tools/Tiberius/model_weights/fungi ]; then
    curl -L -o tools/Tiberius/model_weights/fungi.tar.gz "$FUNGI_WEIGHTS"
    tar -xzf tools/Tiberius/model_weights/fungi.tar.gz -C tools/Tiberius/model_weights
fi

# 5) Smoke test
conda run -n tiberius-workshop python tools/Tiberius/tiberius.py --list_cfg
echo "Setup complete. Now run:  conda activate tiberius-workshop"
