#!/bin/bash
# Build script for CUDA projects

mkdir -p build
cd build
cmake ..
make -j$(nproc)
