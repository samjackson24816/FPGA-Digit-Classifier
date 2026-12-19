#!/usr/bin/env bash
# Set up the project: create the Python venv, install packages, download the dataset into data/.
set -euo pipefail

cd "$(dirname "$0")"

# Python virtual environment in .venv/ (skipped if it already exists)
if [ ! -d .venv ]; then
    python3 -m venv .venv
fi
.venv/bin/pip install --quiet -r requirements.txt

# Dataset
URL="https://archive.ics.uci.edu/ml/machine-learning-databases/optdigits"
cd data

for file in optdigits.tra optdigits.tes optdigits.names; do
    if [ ! -f "$file" ]; then
        curl --fail --location --show-error --silent --output "$file.part" "$URL/$file"
        mv "$file.part" "$file"
    fi
done
