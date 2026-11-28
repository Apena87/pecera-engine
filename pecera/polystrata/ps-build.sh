#!/bin/bash
# Builds strata-poly from carteakey/polystrata-lean inside WSL. Log: ~/build.log
cd ~/polystrata-lean || exit 1
export PATH=/usr/local/cuda-12.5/bin:$PATH
{
  cmake -S engine -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DSTRATA_ENABLE_CUDA=ON \
    -DCMAKE_CUDA_ARCHITECTURES=89 -DSTRATA_BUILD_TESTS=OFF -DSTRATA_BUILD_POLY=ON \
    -DSTRATA_BUILD_HY4=OFF -DSTRATA_BUILD_SPLIT=OFF -DCMAKE_CUDA_COMPILER=/usr/local/cuda-12.5/bin/nvcc &&
  cmake --build build --target strata-poly -j16
  echo "EXIT $?"
} > ~/build.log 2>&1
