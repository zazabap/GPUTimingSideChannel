#ifndef TIMING_UTILS_HPP
#define TIMING_UTILS_HPP

#include <cuda_runtime.h>
#include <chrono>
#include <iostream>

/**
 * GPU Timing Utilities for Side-Channel Analysis
 * 
 * This header provides utilities for precise timing measurements
 * on GPU memory operations, essential for timing side-channel research.
 */

namespace gpu_timing {

/**
 * CUDA Event-based timer for precise GPU timing
 */
class CudaTimer {
private:
    cudaEvent_t start_event;
    cudaEvent_t stop_event;
    bool initialized;

public:
    CudaTimer() : initialized(false) {
        cudaEventCreate(&start_event);
        cudaEventCreate(&stop_event);
        initialized = true;
    }

    ~CudaTimer() {
        if (initialized) {
            cudaEventDestroy(start_event);
            cudaEventDestroy(stop_event);
        }
    }

    void start() {
        cudaEventRecord(start_event);
    }

    void stop() {
        cudaEventRecord(stop_event);
        cudaEventSynchronize(stop_event);
    }

    float elapsed_ms() {
        float milliseconds = 0.0f;
        cudaEventElapsedTime(&milliseconds, start_event, stop_event);
        return milliseconds;
    }

    float elapsed_us() {
        return elapsed_ms() * 1000.0f;
    }
};

/**
 * CPU-based high-resolution timer
 */
class CpuTimer {
private:
    std::chrono::high_resolution_clock::time_point start_time;
    std::chrono::high_resolution_clock::time_point stop_time;
    bool started;

public:
    CpuTimer() : started(false) {}

    void start() {
        start_time = std::chrono::high_resolution_clock::now();
        started = true;
    }

    void stop() {
        if (started) {
            stop_time = std::chrono::high_resolution_clock::now();
        }
    }

    double elapsed_ms() {
        if (!started) return 0.0;
        auto duration = std::chrono::duration_cast<std::chrono::microseconds>(
            stop_time - start_time);
        return duration.count() / 1000.0;
    }

    double elapsed_us() {
        if (!started) return 0.0;
        auto duration = std::chrono::duration_cast<std::chrono::microseconds>(
            stop_time - start_time);
        return static_cast<double>(duration.count());
    }

    double elapsed_ns() {
        if (!started) return 0.0;
        auto duration = std::chrono::duration_cast<std::chrono::nanoseconds>(
            stop_time - start_time);
        return static_cast<double>(duration.count());
    }
};

/**
 * Print GPU device information
 */
inline void print_gpu_info() {
    int deviceCount;
    cudaGetDeviceCount(&deviceCount);

    if (deviceCount == 0) {
        std::cerr << "No CUDA devices found!" << std::endl;
        return;
    }

    for (int i = 0; i < deviceCount; i++) {
        cudaDeviceProp prop;
        cudaGetDeviceProperties(&prop, i);
        
        std::cout << "GPU " << i << ": " << prop.name << std::endl;
        std::cout << "  Compute Capability: " << prop.major << "." << prop.minor << std::endl;
        std::cout << "  Total Memory: " 
                  << prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0) 
                  << " GB" << std::endl;
        std::cout << "  Shared Memory per Block: " 
                  << prop.sharedMemPerBlock / 1024.0 
                  << " KB" << std::endl;
        std::cout << "  L2 Cache Size: " 
                  << prop.l2CacheSize / (1024.0 * 1024.0) 
                  << " MB" << std::endl;
    }
}

/**
 * Check CUDA error and print message
 */
inline void check_cuda_error(cudaError_t err, const char* file, int line) {
    if (err != cudaSuccess) {
        std::cerr << "CUDA error at " << file << ":" << line 
                  << " - " << cudaGetErrorString(err) << std::endl;
    }
}

#define CHECK_CUDA(err) check_cuda_error(err, __FILE__, __LINE__)

} // namespace gpu_timing

#endif // TIMING_UTILS_HPP

