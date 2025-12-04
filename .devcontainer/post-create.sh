#!/bin/bash
set -e

echo "🚀 Setting up GPU Timing Side-Channel Research Environment..."

# Verify CUDA is accessible
echo "📊 Checking CUDA installation..."
if command -v nvcc &> /dev/null; then
    echo "✅ CUDA compiler found:"
    nvcc --version
else
    echo "⚠️  CUDA compiler not found"
fi

# Check GPU access
echo "🎮 Checking GPU access..."
if command -v nvidia-smi &> /dev/null; then
    echo "✅ NVIDIA-SMI found:"
    nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader || echo "⚠️  GPU not accessible (may need nvidia-container-runtime on host)"
else
    echo "⚠️  nvidia-smi not found"
fi

# Verify C++ compiler
echo "🔧 Checking C++ compiler..."
if command -v g++ &> /dev/null; then
    echo "✅ G++ found:"
    g++ --version | head -1
else
    echo "⚠️  G++ not found"
fi

# Verify CMake
echo "📦 Checking CMake..."
if command -v cmake &> /dev/null; then
    echo "✅ CMake found:"
    cmake --version | head -1
else
    echo "⚠️  CMake not found"
fi

# Create example directory structure
echo "📁 Creating project structure..."
mkdir -p src/{cuda,analysis,experiments}
mkdir -p results/{timing,attacks,analysis}
mkdir -p scripts/{benchmarks,utilities}
mkdir -p docs

# Create a CMakeLists.txt template for CUDA projects
cat > /workspace/CMakeLists.txt << 'EOF'
cmake_minimum_required(VERSION 3.18)
project(GPUTimingSideChannel LANGUAGES CXX CUDA)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CUDA_STANDARD 17)
set(CMAKE_CUDA_STANDARD_REQUIRED ON)

# Enable CUDA separable compilation
set(CMAKE_CUDA_SEPARABLE_COMPILATION ON)

# Find CUDA
find_package(CUDA REQUIRED)

# CUDA architecture (RTX 3090: sm_86)
set(CMAKE_CUDA_ARCHITECTURES "86")

# Include directories
include_directories(${CUDA_INCLUDE_DIRS})

# Source files
file(GLOB_RECURSE CUDA_SOURCES "src/cuda/*.cu" "src/cuda/*.cpp")
file(GLOB_RECURSE CPP_SOURCES "src/*.cpp" "src/*.hpp")
list(REMOVE_ITEM CPP_SOURCES ${CUDA_SOURCES})

# Executables
add_executable(test_timing src/cuda/test_timing.cu)
set_target_properties(test_timing PROPERTIES
    CUDA_SEPARABLE_COMPILATION ON
    CUDA_RESOLVE_DEVICE_SYMBOLS ON
)

# Link CUDA libraries
target_link_libraries(test_timing ${CUDA_LIBRARIES})
EOF

# Create a simple CUDA test with better timing
cat > /workspace/src/cuda/test_timing.cu << 'EOF'
#include <cuda_runtime.h>
#include <stdio.h>
#include <chrono>
#include <iostream>

__global__ void simple_kernel(float *data, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        data[idx] = data[idx] * 2.0f;
    }
}

int main() {
    // Get GPU information
    int deviceCount;
    cudaGetDeviceCount(&deviceCount);
    
    if (deviceCount == 0) {
        std::cerr << "No CUDA devices found!" << std::endl;
        return 1;
    }
    
    cudaDeviceProp prop;
    cudaGetDeviceProperties(&prop, 0);
    std::cout << "GPU: " << prop.name << std::endl;
    std::cout << "Compute Capability: " << prop.major << "." << prop.minor << std::endl;
    std::cout << "Total Memory: " << prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0) << " GB" << std::endl;
    std::cout << std::endl;
    
    int n = 1024;
    size_t size = n * sizeof(float);
    
    float *h_data = (float*)malloc(size);
    float *d_data;
    
    // Initialize host data
    for (int i = 0; i < n; i++) {
        h_data[i] = 1.0f;
    }
    
    // Allocate device memory
    cudaError_t err = cudaMalloc(&d_data, size);
    if (err != cudaSuccess) {
        std::cerr << "cudaMalloc failed: " << cudaGetErrorString(err) << std::endl;
        free(h_data);
        return 1;
    }
    
    // Copy to device
    err = cudaMemcpy(d_data, h_data, size, cudaMemcpyHostToDevice);
    if (err != cudaSuccess) {
        std::cerr << "cudaMemcpy H2D failed: " << cudaGetErrorString(err) << std::endl;
        cudaFree(d_data);
        free(h_data);
        return 1;
    }
    
    // Launch kernel with timing using CUDA events for precise timing
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);
    
    cudaEventRecord(start);
    simple_kernel<<<1, 256>>>(d_data, n);
    cudaEventRecord(stop);
    cudaEventSynchronize(stop);
    
    float milliseconds = 0;
    cudaEventElapsedTime(&milliseconds, start, stop);
    
    std::cout << "Kernel execution time: " << milliseconds << " ms" << std::endl;
    
    // Copy back
    err = cudaMemcpy(h_data, d_data, size, cudaMemcpyDeviceToHost);
    if (err != cudaSuccess) {
        std::cerr << "cudaMemcpy D2H failed: " << cudaGetErrorString(err) << std::endl;
    } else {
        std::cout << "First few results: " << h_data[0] << " " << h_data[1] << " " << h_data[2] << std::endl;
    }
    
    // Cleanup
    cudaEventDestroy(start);
    cudaEventDestroy(stop);
    cudaFree(d_data);
    free(h_data);
    
    std::cout << "✅ CUDA test completed successfully!" << std::endl;
    return 0;
}
EOF

# Test CUDA compilation
echo "🧪 Testing CUDA compilation..."
if [ -f "/workspace/src/cuda/test_timing.cu" ]; then
    cd /workspace
    if nvcc src/cuda/test_timing.cu -o test_timing -std=c++17 2>/dev/null; then
        echo "✅ CUDA compilation test passed"
        if [ -f "test_timing" ]; then
            echo "   Binary created: ./test_timing"
        fi
    else
        echo "⚠️  CUDA compilation test failed (may need GPU runtime)"
    fi
fi

# Create a build script
cat > /workspace/build.sh << 'EOF'
#!/bin/bash
# Build script for CUDA projects

mkdir -p build
cd build
cmake ..
make -j$(nproc)
EOF
chmod +x /workspace/build.sh

echo ""
echo "✅ Environment setup complete!"
echo ""
echo "📝 Next steps:"
echo "   1. Compile CUDA test directly: nvcc src/cuda/test_timing.cu -o test_timing -std=c++17"
echo "   2. Or use CMake: ./build.sh"
echo "   3. Run: ./build/test_timing (or ./test_timing)"
echo ""
echo "📚 For timing side-channel research:"
echo "   - CUDA development tools ready (nvcc, CUDA runtime)"
echo "   - C++17 compiler (g++, clang)"
echo "   - CMake build system configured"
echo "   - Project structure created in src/, results/, scripts/"
echo ""
echo "💡 Development tips:"
echo "   - Write CUDA kernels in src/cuda/*.cu"
echo "   - Use CMakeLists.txt for project management"
echo "   - Profile with Nsight Compute (if available)"
echo ""

