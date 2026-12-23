#!/usr/bin/env bash
# Downloads the TSE files used by this example (about 40 MB).
set -euo pipefail
cd "$(dirname "$0")/data" && mkdir -p full && cd full
for state in AC AP RR; do
  for year in 2018 2022; do
    file="votacao_secao_${year}_${state}.zip"
    [ -f "$file" ] || curl -fsS -o "$file" "https://cdn.tse.jus.br/estatistica/sead/odsele/votacao_secao/$file"
  done
done
