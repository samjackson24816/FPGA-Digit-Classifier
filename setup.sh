#!/usr/bin/env bash
# Download the dataset into data/.
set -euo pipefail

URL="https://archive.ics.uci.edu/ml/machine-learning-databases/optdigits"
cd "$(dirname "$0")/data"

for file in optdigits.tra optdigits.tes optdigits.names; do
    if [ ! -f "$file" ]; then
        curl --fail --location --show-error --silent --output "$file.part" "$URL/$file"
        mv "$file.part" "$file"
    fi
done
