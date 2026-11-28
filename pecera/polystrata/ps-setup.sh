#!/bin/bash
# Runs PolyStrata's own setup for Inkling 2 Mini with our GSQ IQ3_S file, without starting the server.
cd ~/polystrata-lean
[ -x ~/ps-venv/bin/python ] || python3 -m venv ~/ps-venv
~/ps-venv/bin/python terminal/setup.py --family inkling --custom-gguf ~/models/iq3s.gguf --context 131072 --vision no --no-draft \
  --port 9310 --data-dir ~/PolyStrata-data --yes --no-start --build > ~/ps-setup.log 2>&1
echo "EXIT $?" >> ~/ps-setup.log
