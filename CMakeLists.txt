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
