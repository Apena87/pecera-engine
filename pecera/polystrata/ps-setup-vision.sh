#!/bin/bash
# Re-runs PolyStrata's setup for Inkling with the picture reader on the CPU, without starting the server, so it builds
# strata-vision and writes the vision section of its run config. Our own config is updated from it afterwards.
# The local mmproj (from the llama.cpp setup) is offered beside the model file first, so setup can use it without a download.
cp -n /mnt/c/Llama/inkling-fast/models/mmproj-Inkling-2-Mini-BF16.gguf ~/models/ 2>/dev/null
cd ~/polystrata-lean
~/ps-venv/bin/python terminal/setup.py --family inkling --custom-gguf ~/models/iq3s.gguf --context 131072 --vision cpu --no-draft \
  --port 9310 --data-dir ~/PolyStrata-data --yes --no-start --build > ~/ps-setup-vision.log 2>&1
echo "EXIT $?" >> ~/ps-setup-vision.log
