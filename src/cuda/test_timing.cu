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
