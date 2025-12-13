# GPU Access Troubleshooting

## Issue: CUDA Can't Find Devices / nvidia-smi Fails

If you're experiencing:
- `nvidia-smi: Failed to initialize NVML: Unknown Error`
- CUDA programs report "No CUDA devices found!"
- But `/dev/nvidia*` devices exist

## Root Cause

The container may not have been started with proper GPU access, even though device files are present. This is a container runtime configuration issue.

## Solutions

### 1. Restart the Container (Recommended)

The devcontainer needs to be rebuilt/restarted with proper GPU access:

1. **In VS Code**: 
   - Command Palette (`Ctrl+Shift+P` or `Cmd+Shift+P`)
   - Run: "Remote-Containers: Rebuild Container"
   - Or: "Remote-Containers: Reopen in Container"

2. **Verify on Host** (before restarting):
   ```bash
   # On the HOST system (not in container):
   docker run --rm --gpus all nvidia/cuda:12.2.0-base-ubuntu22.04 nvidia-smi
   ```
   If this fails, the host needs `nvidia-container-toolkit` installed.

### 2. Host System Requirements

Ensure the **host system** has:

1. **NVIDIA Container Toolkit** installed:
   ```bash
   # On Ubuntu/Debian host:
   distribution=$(. /etc/os-release;echo $ID$VERSION_ID)
   curl -s -L https://nvidia.github.io/nvidia-docker/gpgkey | sudo apt-key add -
   curl -s -L https://nvidia.github.io/nvidia-docker/$distribution/nvidia-docker.list | sudo tee /etc/apt/sources.list.d/nvidia-docker.list
   sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit
   sudo systemctl restart docker
   ```

2. **NVIDIA Driver** installed (check with `nvidia-smi` on host)

3. **Docker** configured to use NVIDIA runtime

### 3. Verify Container Configuration

The `.devcontainer/devcontainer.json` should have:
```json
"runArgs": [
    "--gpus=all",
    "--ipc=host"
]
```

### 4. Diagnostic Commands

Inside the container, run:
```bash
# Check device files
ls -la /dev/nvidia*

# Check driver info
cat /proc/driver/nvidia/version

# Check GPU info
cat /proc/driver/nvidia/gpus/*/information

# Run diagnostic script
./scripts/utilities/check_gpu.sh
```

### 5. Workaround (If Container Can't Be Restarted)

If you cannot restart the container immediately, you can still:
- ✅ Compile CUDA code (`nvcc` works)
- ✅ Develop and test compilation
- ❌ Run CUDA programs (requires GPU access)

## Expected Behavior After Fix

After proper container restart:
- `nvidia-smi` should work and show GPU information
- CUDA programs should detect devices
- `./test_timing` should run successfully

## Additional Notes

- The CUDA compiler (`nvcc`) works independently of GPU runtime access
- You can develop and compile code even without GPU access
- Running CUDA programs requires active GPU access
- The container configuration is correct; the issue is container startup

