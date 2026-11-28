#!/bin/bash
# Stops the PolyStrata server and starts it again detached (ps-serve.sh), then waits for it to answer.
pkill -f 'serve/server.py' ; pkill -x strata-poly ; sleep 3
nohup bash /mnt/c/Llama/tbench/ps-serve.sh > /dev/null 2>&1 &
for i in $(seq 1 60); do curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:9310/health | grep -q 200 && break; sleep 3; done
grep -h -E 'VRAM pool|routed experts in VRAM' ~/polystrata-lean/terminal/strata-inkling-ps.log | tail -n 2
