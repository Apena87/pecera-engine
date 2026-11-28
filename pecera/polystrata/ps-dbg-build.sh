#!/bin/bash
# Debug-symbol build of strata-poly (same flags as the release one, RelWithDebInfo) for a crash backtrace. Log: ~/build-dbg.log
cd ~/polystrata-lean || exit 1
export PATH=/usr/local/cuda-12.5/bin:$PATH
{
  cmake -S engine -B build-dbg -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DSTRATA_ENABLE_CUDA=ON \
    -DCMAKE_CUDA_ARCHITECTURES=89 -DSTRATA_BUILD_TESTS=OFF -DSTRATA_BUILD_POLY=ON \
    -DSTRATA_BUILD_HY4=OFF -DSTRATA_BUILD_SPLIT=OFF -DCMAKE_CUDA_COMPILER=/usr/local/cuda-12.5/bin/nvcc &&
  cmake --build build-dbg --target strata-poly -j16
  echo "EXIT $?"
} > ~/build-dbg.log 2>&1
