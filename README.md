# GPU Memory Timing Side-Channel Analysis

Research project on GPU memory timing side-channel attacks and analysis.

## Overview

This project investigates GPU memory timing side-channels, adapting CPU side-channel attack techniques (Flush+Reload, Prime+Probe) to GPU architectures. The research focuses on comprehensive timing characterization of GPU memory hierarchy and security analysis.

## Hardware

- **GPU**: NVIDIA RTX 3090
- **CUDA Compute Capability**: 8.6 (sm_86)

## Development Environment

This project uses a Docker devcontainer for consistent C++/CUDA development. See [.devcontainer/README.md](.devcontainer/README.md) for setup instructions.

### Quick Start

1. Open in VS Code with Remote-Containers extension
2. Reopen in Container
3. Wait for container build (first time: ~10-15 minutes)
4. Verify setup: `./verify_setup.sh`
5. Test CUDA: `nvcc src/cuda/test_timing.cu -o test_timing -std=c++17 && ./test_timing`

## Project Structure

```
.
├── .devcontainer/      # Docker devcontainer configuration
├── src/
│   ├── cuda/          # CUDA kernel implementations (.cu files)
│   ├── analysis/      # C++ analysis and measurement code
│   ├── experiments/   # Experiment implementations
│   └── utilities/     # Utility headers and helper functions
├── results/
│   ├── timing/        # Timing measurement results
│   ├── attacks/       # Attack experiment results
│   └── analysis/      # Analysis outputs
├── scripts/
│   ├── benchmarks/    # Benchmarking utilities
│   └── utilities/     # Helper functions
├── docs/              # Documentation
└── Research.md        # Research survey and plan
```

## Research Plan

Based on the comprehensive research survey, this project follows a three-phase approach:

### Phase 1: Timing Measurement Framework (Months 1-3)
- Develop comprehensive timing measurement framework
- Characterize GPU memory hierarchy (L1/L2 cache, shared memory, global memory)
- Map cache sizes and associativity through timing

### Phase 2: Side-Channel Analysis (Months 4-6)
- Adapt CPU side-channel techniques to GPU
- Develop GPU-specific attack primitives
- Security analysis and vulnerability assessment

### Phase 3: Evaluation & Documentation (Months 7-9)
- Comprehensive evaluation on RTX 3090
- Research paper writing
- Reproducibility package

## Dependencies

- **CUDA 12.2** development toolkit (included in devcontainer)
- **C++17** compiler (GCC/Clang)
- **CMake** 3.18+ for build system
- All dependencies are included in the devcontainer Docker image

## Troubleshooting

### GPU Access Issues

If CUDA programs report "No CUDA devices found!" or `nvidia-smi` fails:
- See [.devcontainer/TROUBLESHOOTING.md](.devcontainer/TROUBLESHOOTING.md) for detailed solutions
- Most commonly: container needs to be restarted with proper GPU access
- Run diagnostic: `./scripts/utilities/check_gpu.sh`

### CUDA Compiler Not Found

If `nvcc: command not found`:
- CUDA paths are configured in `~/.bashrc`
- Run `source ~/.bashrc` or open a new terminal
- Verify: `nvcc --version`

## References

See `Research.md` for comprehensive literature survey and research plan.

## License

[Add your license here]

