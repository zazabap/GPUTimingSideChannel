# GPU Timing Side-Channel Research - DevContainer Setup

This devcontainer provides a complete development environment for GPU memory timing side-channel analysis research.

## Prerequisites

### Host System Requirements

1. **Docker** with NVIDIA Container Runtime support
   ```bash
   # Install nvidia-container-toolkit (if not already installed)
   distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
   curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
   curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | sudo tee /etc/apt/sources.list.d/nvidia-docker.list
   sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit
   sudo systemctl restart docker
   ```

2. **NVIDIA GPU Driver** (for RTX 3090)
   - Driver version 450.80.02 or later recommended
   - Verify with: `nvidia-smi`

3. **VS Code** with Remote-Containers extension

## Container Features

- **CUDA 12.2** development toolkit
- **C++17** compiler (GCC, Clang)
- **CMake** build system
- **Build tools**: gcc, g++, cmake, make
- **Development tools**: git, vim, nano, gdb, valgrind
- **Code quality**: clang-format, clang-tidy, cppcheck

## Getting Started

1. **Open in VS Code**
   - Open the workspace folder in VS Code
   - VS Code should prompt to "Reopen in Container"
   - Or use Command Palette: "Remote-Containers: Reopen in Container"

2. **Wait for Container Build**
   - First build may take 10-15 minutes
   - Subsequent starts are much faster

3. **Verify Setup**
   ```bash
   # Run verification script
   ./verify_setup.sh
   
   # Test CUDA compilation directly
   nvcc src/cuda/test_timing.cu -o test_timing -std=c++17
   ./test_timing
   
   # Or use CMake
   ./build.sh
   ./build/test_timing
   ```

## Project Structure

```
/workspace/
├── src/
│   ├── cuda/          # CUDA kernel code
│   ├── analysis/      # Analysis scripts
│   └── experiments/   # Experiment code
├── results/
│   ├── timing/        # Timing measurement results
│   ├── attacks/       # Attack experiment results
│   └── analysis/      # Analysis outputs
├── scripts/
│   ├── benchmarks/    # Benchmarking scripts
│   └── utilities/     # Utility functions
└── docs/              # Documentation
```

## GPU Access

The container is configured with `--gpus=all` to access all GPUs. Verify access:

```bash
nvidia-smi
python3 -c "import pycuda.driver as drv; drv.init(); print(drv.Device(0).name())"
```

## Development Workflow

### CUDA Development

1. Write CUDA kernels in `src/cuda/*.cu` files
2. Compile with `nvcc` or use CMake build system
3. Use CMakeLists.txt for project management
4. Profile with Nsight Compute (if available on host)

### C++ Development

1. Write C++ code in `src/` directory
2. Use C++17 standard (configured in CMakeLists.txt)
3. Compile with CMake: `./build.sh` or `mkdir build && cd build && cmake .. && make`
4. Use clang-format for code formatting
5. Use gdb for debugging

### Timing Measurements

For timing side-channel research:
- Use CUDA events for precise timing
- Measure memory access latencies
- Analyze cache behavior through timing

## Troubleshooting

### GPU Not Accessible

If `nvidia-smi` doesn't work in container:
- Verify nvidia-container-toolkit is installed on host
- Check Docker daemon has GPU support: `docker run --rm --gpus all nvidia/cuda:12.2.0-base-ubuntu22.04 nvidia-smi`

### CUDA Compilation Errors

If CUDA compilation fails:
- Verify GPU runtime is available: `nvidia-smi`
- Check CUDA version: `nvcc --version`
- Ensure compute capability matches RTX 3090 (sm_86)

### CUDA Compilation Errors

Ensure you're using the correct CUDA version (12.2) and compute capability for RTX 3090 (sm_86).

## Next Steps for Research

Based on your research plan:

1. **Phase 1: Timing Measurement Framework**
   - Develop microbenchmarks in `src/cuda/`
   - Measure L1/L2 cache timing
   - Characterize memory hierarchy

2. **Phase 2: Side-Channel Analysis**
   - Adapt CPU techniques (Flush+Reload, Prime+Probe)
   - Develop GPU-specific attack primitives
   - Security analysis

3. **Phase 3: Evaluation**
   - Test on RTX 3090
   - Document findings
   - Prepare research paper

## Resources

- [CUDA Programming Guide](https://docs.nvidia.com/cuda/cuda-c-programming-guide/)
- [CUDA C++ Programming Guide](https://docs.nvidia.com/cuda/cuda-c-programming-guide/index.html)
- [CMake Documentation](https://cmake.org/documentation/)
- [Nsight Compute](https://developer.nvidia.com/nsight-compute) (install on host if needed)
- [CUDA Best Practices Guide](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/)

