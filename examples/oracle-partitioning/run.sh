#!/usr/bin/env bash
# ./run.sh          sample data (seconds to load)
# ./run.sh --full   downloads and loads the real files
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] || echo "ORACLE_PASSWORD=A$(openssl rand -hex 12)" > .env
set -a; . ./.env; set +a
data=data/sample
if [ "${1:-}" = "--full" ]; then ./get_data.sh; data=data/full; fi
docker compose up -d --wait --wait-timeout 600
deps=(--with oracledb==3.* --with pytest==8.*)
uv run -q "${deps[@]}" python load.py "$data"
uv run -q "${deps[@]}" pytest -q test_partitioning.py
# the recorded evidence comes from the real data only
if [ "${1:-}" = "--full" ]; then uv run -q "${deps[@]}" python report.py; fi
