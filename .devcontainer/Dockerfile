# Use NVIDIA CUDA base image with development tools
# CUDA 12.2 with Ubuntu 22.04
FROM nvidia/cuda:12.2.0-devel-ubuntu22.04

# Avoid prompts from apt
ENV DEBIAN_FRONTEND=noninteractive

# Set working directory
WORKDIR /workspace

# Install system dependencies and C++ build tools
RUN apt-get update && apt-get install -y \
    build-essential \
    cmake \
    git \
    wget \
    curl \
    vim \
    nano \
    gdb \
    valgrind \
    pkg-config \
    libssl-dev \
    software-properties-common \
    clang \
    clang-format \
    clang-tidy \
    cppcheck \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root user for development
RUN useradd -m -s /bin/bash developer && \
    usermod -aG sudo developer && \
    echo "developer ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Set up CUDA environment variables
ENV CUDA_HOME=/usr/local/cuda
ENV PATH=${CUDA_HOME}/bin:${PATH}
ENV LD_LIBRARY_PATH=${CUDA_HOME}/lib64:${LD_LIBRARY_PATH}
ENV NVIDIA_VISIBLE_DEVICES=all
ENV NVIDIA_DRIVER_CAPABILITIES=compute,utility

# Install additional tools
RUN apt-get update && apt-get install -y \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Create directories for research work
RUN mkdir -p /workspace/{src,experiments,results,scripts} && \
    chown -R developer:developer /workspace

# Switch to non-root user
USER developer

# Verify CUDA and C++ installation
RUN nvcc --version && \
    g++ --version && \
    cmake --version

# Set default shell
SHELL ["/bin/bash", "-c"]

