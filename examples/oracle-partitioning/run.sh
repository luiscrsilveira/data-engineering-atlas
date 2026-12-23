#!/usr/bin/env bash
# Generates the data, runs the tests, then replays the lab and records its output.
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] || echo "ORACLE_PASSWORD=A$(openssl rand -hex 12)" > .env
set -a; . ./.env; set +a
docker compose up -d --wait --wait-timeout 600
deps=(--with oracledb==3.* --with pytest==8.*)
uv run -q "${deps[@]}" python load.py
uv run -q "${deps[@]}" pytest -q test_partitioning.py
uv run -q "${deps[@]}" python lab.py
