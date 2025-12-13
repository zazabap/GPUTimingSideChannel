#!/bin/bash
# GPU and CUDA diagnostic script

echo "=== GPU and CUDA Diagnostic ==="
echo ""

echo "1. Checking NVIDIA device files..."
if [ -e /dev/nvidia0 ]; then
    echo "   ✅ /dev/nvidia0 exists"
    ls -l /dev/nvidia0
else
    echo "   ❌ /dev/nvidia0 not found"
fi

echo ""
echo "2. Checking NVIDIA driver info..."
if [ -f /proc/driver/nvidia/version ]; then
    echo "   ✅ Driver info available:"
    cat /proc/driver/nvidia/version
else
    echo "   ❌ No driver info in /proc"
fi

echo ""
echo "3. Checking GPU information..."
if [ -d /proc/driver/nvidia/gpus ]; then
    echo "   ✅ GPU info available:"
    for gpu in /proc/driver/nvidia/gpus/*/information; do
        if [ -f "$gpu" ]; then
            echo "   GPU: $(grep '^Model:' "$gpu" | cut -d: -f2 | xargs)"
        fi
    done
else
    echo "   ❌ No GPU info in /proc"
fi

echo ""
echo "4. Checking nvidia-smi..."
if command -v nvidia-smi &> /dev/null; then
    echo "   ✅ nvidia-smi found at: $(which nvidia-smi)"
    echo "   Attempting to run nvidia-smi..."
    nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>&1 || echo "   ⚠️  nvidia-smi failed (but this may not prevent CUDA from working)"
else
    echo "   ❌ nvidia-smi not found"
fi

echo ""
echo "5. Checking CUDA compiler..."
if command -v nvcc &> /dev/null; then
    echo "   ✅ nvcc found:"
    nvcc --version | head -3
else
    echo "   ❌ nvcc not found"
fi

echo ""
echo "6. Checking CUDA runtime libraries..."
if [ -f /usr/local/cuda/lib64/libcudart.so ]; then
    echo "   ✅ CUDA runtime library found"
else
    echo "   ⚠️  CUDA runtime library not found in standard location"
fi

echo ""
echo "7. Testing CUDA device enumeration (if test program exists)..."
if [ -f "/workspace/test_timing" ]; then
    echo "   Running test_timing..."
    /workspace/test_timing 2>&1 | head -10
elif [ -f "/workspace/build/test_timing" ]; then
    echo "   Running build/test_timing..."
    /workspace/build/test_timing 2>&1 | head -10
else
    echo "   ℹ️  No test program found. Compile with: nvcc src/cuda/test_timing.cu -o test_timing -std=c++17"
fi

echo ""
echo "=== Diagnostic Complete ==="
echo ""
echo "Note: nvidia-smi may fail, but CUDA runtime can still work if devices are accessible."
echo "The key is whether CUDA can enumerate devices, not whether nvidia-smi works."

