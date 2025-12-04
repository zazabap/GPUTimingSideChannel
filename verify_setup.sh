#!/bin/bash
# Quick verification script for devcontainer setup
# Run this after opening the container to verify everything works

echo "🔍 Verifying GPU Timing Side-Channel Research Environment..."
echo ""

# Check CUDA
echo "1. Checking CUDA installation..."
if command -v nvcc &> /dev/null; then
    echo "   ✅ nvcc found"
    nvcc --version | head -1
else
    echo "   ❌ nvcc not found"
fi

# Check GPU access
echo ""
echo "2. Checking GPU access..."
if command -v nvidia-smi &> /dev/null; then
    if nvidia-smi &> /dev/null; then
        echo "   ✅ GPU accessible"
        nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader | head -1
    else
        echo "   ⚠️  nvidia-smi failed (GPU may not be accessible)"
    fi
else
    echo "   ⚠️  nvidia-smi not found"
fi

# Check C++ compiler
echo ""
echo "3. Checking C++ compiler..."
if command -v g++ &> /dev/null; then
    echo "   ✅ G++ found: $(g++ --version | head -1)"
else
    echo "   ❌ G++ not found"
fi

# Check CMake
echo ""
echo "4. Checking CMake..."
if command -v cmake &> /dev/null; then
    echo "   ✅ CMake found: $(cmake --version | head -1)"
else
    echo "   ❌ CMake not found"
fi

# Check project structure
echo ""
echo "5. Checking project structure..."
dirs=("src/cuda" "src/analysis" "results/timing" "scripts/benchmarks")
for dir in "${dirs[@]}"; do
    if [ -d "$dir" ]; then
        echo "   ✅ $dir/"
    else
        echo "   ⚠️  $dir/ missing"
    fi
done

# Test CUDA compilation
echo ""
echo "6. Testing CUDA compilation..."
if [ -f "src/cuda/test_timing.cu" ]; then
    if nvcc src/cuda/test_timing.cu -o /tmp/test_timing -std=c++17 2>/dev/null; then
        echo "   ✅ CUDA compilation successful"
        if [ -f "/tmp/test_timing" ]; then
            echo "   ✅ Test binary created"
        fi
    else
        echo "   ⚠️  CUDA compilation failed (check GPU runtime)"
    fi
else
    echo "   ⚠️  test_timing.cu not found"
fi

echo ""
echo "✅ Verification complete!"
echo ""
echo "Next steps:"
echo "  - Review .devcontainer/README.md for detailed setup"
echo "  - Start developing CUDA code in src/cuda/"
echo "  - Use CMake for building: ./build.sh"
echo "  - Compile directly: nvcc src/cuda/test_timing.cu -o test_timing -std=c++17"

