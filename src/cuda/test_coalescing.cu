#include <cuda_runtime.h>
#include <stdio.h>
#include <iostream>
#include <chrono>

/**
 * COALESCED ACCESS PATTERN
 * Threads in a warp access consecutive memory locations
 * This allows the coalescing unit to combine 32 accesses into fewer transactions
 */
__global__ void coalesced_access(float *data, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        // Sequential access pattern: thread 0 -> data[0], thread 1 -> data[1], etc.
        // This is COALESCED - all threads in a warp access consecutive memory
        data[idx] = data[idx] * 2.0f;
    }
}

/**
 * NON-COALESCED ACCESS PATTERN
 * Threads in a warp access scattered memory locations
 * This causes the coalescing unit to issue multiple separate transactions
 */
__global__ void non_coalesced_access(float *data, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        // Strided access pattern: thread 0 -> data[0], thread 1 -> data[32], thread 2 -> data[64], etc.
        // This is NON-COALESCED - threads access memory with large stride
        int stride = 32; // Warp size
        int scattered_idx = (idx / stride) + (idx % stride) * (n / stride);
        if (scattered_idx < n) {
            data[scattered_idx] = data[scattered_idx] * 2.0f;
        }
    }
}

/**
 * ANOTHER NON-COALESCED PATTERN
 * Random or irregular access pattern
 */
__global__ void non_coalesced_random_access(float *data, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        // Reverse access pattern: thread 0 -> data[n-1], thread 1 -> data[n-2], etc.
        // This is NON-COALESCED - threads access memory in reverse order
        int reverse_idx = n - 1 - idx;
        if (reverse_idx >= 0) {
            data[reverse_idx] = data[reverse_idx] * 2.0f;
        }
    }
}

/**
 * COALESCED ACCESS WITH OFFSET
 * Even with an offset, if threads access consecutive locations, it's still coalesced
 */
__global__ void coalesced_with_offset(float *data, int n, int offset) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    int access_idx = idx + offset;
    if (access_idx < n) {
        // Still coalesced as long as threads access consecutive memory locations
        data[access_idx] = data[access_idx] * 2.0f;
    }
}

/**
 * NON-COALESCED DUE TO MISALIGNMENT
 * Access pattern that doesn't align with warp boundaries
 */
__global__ void misaligned_access(float *data, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    // Add a small offset that breaks alignment
    int misaligned_idx = idx + 1; // Offset by 1, breaking coalescing
    if (misaligned_idx < n) {
        data[misaligned_idx] = data[misaligned_idx] * 2.0f;
    }
}

// Helper function to time kernel execution
float time_kernel(void (*kernel)(float*, int), float *d_data, int n, int blocks, int threads) {
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);
    
    // Warm-up run
    kernel<<<blocks, threads>>>(d_data, n);
    cudaDeviceSynchronize();
    
    // Actual timing
    cudaEventRecord(start);
    for (int i = 0; i < 100; i++) {
        kernel<<<blocks, threads>>>(d_data, n);
    }
    cudaEventRecord(stop);
    cudaEventSynchronize(stop);
    
    float milliseconds = 0;
    cudaEventElapsedTime(&milliseconds, start, stop);
    
    cudaEventDestroy(start);
    cudaEventDestroy(stop);
    
    return milliseconds / 100.0f; // Average time per kernel launch
}

int main() {
    // Get GPU information
    int deviceCount;
    cudaError_t err = cudaGetDeviceCount(&deviceCount);
    
    if (err != cudaSuccess) {
        std::cerr << "Error querying CUDA devices: " << cudaGetErrorString(err) << std::endl;
        std::cerr << "Possible causes:" << std::endl;
        std::cerr << "  - No GPU hardware available" << std::endl;
        std::cerr << "  - GPU drivers not installed or not loaded" << std::endl;
        std::cerr << "  - Running in container without GPU passthrough" << std::endl;
        std::cerr << "  - CUDA runtime not properly configured" << std::endl;
        return 1;
    }
    
    if (deviceCount == 0) {
        std::cerr << "No CUDA devices found!" << std::endl;
        std::cerr << "This program requires a CUDA-capable GPU to run." << std::endl;
        std::cerr << "Please ensure:" << std::endl;
        std::cerr << "  1. A CUDA-capable GPU is installed" << std::endl;
        std::cerr << "  2. GPU drivers are installed and loaded" << std::endl;
        std::cerr << "  3. If using Docker, GPU access is enabled (--gpus all)" << std::endl;
        return 1;
    }
    
    cudaDeviceProp prop;
    cudaGetDeviceProperties(&prop, 0);
    std::cout << "=== GPU Information ===" << std::endl;
    std::cout << "GPU: " << prop.name << std::endl;
    std::cout << "Compute Capability: " << prop.major << "." << prop.minor << std::endl;
    std::cout << "Warp Size: " << prop.warpSize << " threads" << std::endl;
    std::cout << "Total Memory: " << prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0) << " GB" << std::endl;
    std::cout << std::endl;
    
    // Test parameters
    int n = 1024 * 1024; // 1M elements
    size_t size = n * sizeof(float);
    
    float *h_data = (float*)malloc(size);
    float *d_data;
    
    // Initialize host data
    for (int i = 0; i < n; i++) {
        h_data[i] = 1.0f;
    }
    
    // Allocate device memory
    err = cudaMalloc(&d_data, size);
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
    
    // Launch configuration
    int threadsPerBlock = 256;
    int blocksPerGrid = (n + threadsPerBlock - 1) / threadsPerBlock;
    
    std::cout << "=== Memory Coalescing Performance Test ===" << std::endl;
    std::cout << "Array size: " << n << " elements (" << size / (1024.0 * 1024.0) << " MB)" << std::endl;
    std::cout << "Threads per block: " << threadsPerBlock << std::endl;
    std::cout << "Blocks per grid: " << blocksPerGrid << std::endl;
    std::cout << std::endl;
    
    // Test 1: Coalesced access (optimal)
    std::cout << "1. COALESCED ACCESS (Sequential)" << std::endl;
    float time_coalesced = time_kernel(coalesced_access, d_data, n, blocksPerGrid, threadsPerBlock);
    std::cout << "   Time: " << time_coalesced << " ms" << std::endl;
    std::cout << "   ✓ Threads access consecutive memory locations" << std::endl;
    std::cout << "   ✓ Coalescing unit combines 32 accesses into 1-2 transactions" << std::endl;
    std::cout << std::endl;
    
    // Reset data
    cudaMemcpy(d_data, h_data, size, cudaMemcpyHostToDevice);
    
    // Test 2: Non-coalesced access (strided)
    std::cout << "2. NON-COALESCED ACCESS (Strided)" << std::endl;
    float time_strided = time_kernel(non_coalesced_access, d_data, n, blocksPerGrid, threadsPerBlock);
    std::cout << "   Time: " << time_strided << " ms" << std::endl;
    std::cout << "   ✗ Threads access memory with large stride" << std::endl;
    std::cout << "   ✗ Coalescing unit cannot combine accesses" << std::endl;
    std::cout << "   Slowdown: " << (time_strided / time_coalesced) << "x" << std::endl;
    std::cout << std::endl;
    
    // Reset data
    cudaMemcpy(d_data, h_data, size, cudaMemcpyHostToDevice);
    
    // Test 3: Non-coalesced access (reverse)
    std::cout << "3. NON-COALESCED ACCESS (Reverse)" << std::endl;
    float time_reverse = time_kernel(non_coalesced_random_access, d_data, n, blocksPerGrid, threadsPerBlock);
    std::cout << "   Time: " << time_reverse << " ms" << std::endl;
    std::cout << "   ✗ Threads access memory in reverse order" << std::endl;
    std::cout << "   ✗ Coalescing unit cannot combine accesses" << std::endl;
    std::cout << "   Slowdown: " << (time_reverse / time_coalesced) << "x" << std::endl;
    std::cout << std::endl;
    
    // Reset data
    cudaMemcpy(d_data, h_data, size, cudaMemcpyHostToDevice);
    
    // Test 4: Coalesced with offset
    std::cout << "4. COALESCED ACCESS (With Offset)" << std::endl;
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);
    cudaEventRecord(start);
    for (int i = 0; i < 100; i++) {
        coalesced_with_offset<<<blocksPerGrid, threadsPerBlock>>>(d_data, n, 0);
    }
    cudaEventRecord(stop);
    cudaEventSynchronize(stop);
    float time_offset = 0;
    cudaEventElapsedTime(&time_offset, start, stop);
    time_offset /= 100.0f;
    std::cout << "   Time: " << time_offset << " ms" << std::endl;
    std::cout << "   ✓ Even with offset, consecutive access is still coalesced" << std::endl;
    std::cout << std::endl;
    
    cudaEventDestroy(start);
    cudaEventDestroy(stop);
    
    // Reset data
    cudaMemcpy(d_data, h_data, size, cudaMemcpyHostToDevice);
    
    // Test 5: Misaligned access
    std::cout << "5. MISALIGNED ACCESS (Offset by 1)" << std::endl;
    float time_misaligned = time_kernel(misaligned_access, d_data, n, blocksPerGrid, threadsPerBlock);
    std::cout << "   Time: " << time_misaligned << " ms" << std::endl;
    std::cout << "   ✗ Small offset breaks alignment, reducing coalescing efficiency" << std::endl;
    std::cout << "   Slowdown: " << (time_misaligned / time_coalesced) << "x" << std::endl;
    std::cout << std::endl;
    
    // Summary
    std::cout << "=== Summary ===" << std::endl;
    std::cout << "Coalesced access is " << (time_strided / time_coalesced) << "x faster than strided access" << std::endl;
    std::cout << "Coalesced access is " << (time_reverse / time_coalesced) << "x faster than reverse access" << std::endl;
    std::cout << std::endl;
    std::cout << "Key Takeaway:" << std::endl;
    std::cout << "The coalescing unit combines memory requests from threads in a warp" << std::endl;
    std::cout << "when they access consecutive memory locations. This dramatically" << std::endl;
    std::cout << "improves memory bandwidth utilization." << std::endl;
    
    // Cleanup
    cudaFree(d_data);
    free(h_data);
    
    std::cout << std::endl << "✅ Coalescing test completed successfully!" << std::endl;
    return 0;
}

