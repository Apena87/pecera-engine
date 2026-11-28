#!/bin/bash
# OpenAI-compatible PolyStrata server for Inkling-2-Mini GSQ-RCO IQ3_S + DFlash2 on port 9310.
# Config: C:\Llama\tbench\ps-inkling.json (copied in). Log: ~/ps-server.log
cp /mnt/c/Llama/tbench/ps-inkling.json ~/polystrata-lean/terminal/strata-inkling-ps.json
cd ~/polystrata-lean/terminal
exec taskset -c 0-15 ~/ps-venv/bin/python serve/server.py --engine strata --config strata-inkling-ps.json --port ${PS_PORT:-9310} "$@" > ~/ps-server.log 2>&1
