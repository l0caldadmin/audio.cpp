# SYCL (Intel GPUs)

SYCL is disabled by default. It runs ggml's SYCL backend through the Intel oneAPI DPC++ compiler and Level Zero.

## Requirements

- Intel oneAPI Base Toolkit with the DPC++ compiler (`icx`/`icpx`), oneMKL, and oneDNN.
- An Intel GPU with a working Level Zero driver.


## Linux
### Build

```bash
source /opt/intel/oneapi/setvars.sh
cmake -S . -B build/sycl -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=icx -DCMAKE_CXX_COMPILER=icpx \
  -DENGINE_ENABLE_SYCL=ON
cmake --build build/sycl --target audiocpp_cli -j 8
```

oneDNN is used for SYCL matrix multiplication when ggml finds it (`GGML_SYCL_DNN`, on by default). `ENGINE_ENABLE_SYCL` also turns on `GGML_SYCL_F16`, which runs those matmuls in F16. Pass `-DGGML_SYCL_F16=OFF` to keep them in F32.

### Run

Load the oneAPI environment in the shell that runs the binary, then pass `--backend sycl`. Use `--list-devices` and `--device <index>` to pick a GPU. To hide other SYCL devices, set `ONEAPI_DEVICE_SELECTOR=level_zero:gpu` (or `level_zero:<index>`).


## Windows
### I. Setup environment

1. Install Visual Studio
If you already have a recent version of Microsoft Visual Studio (2022+), you can skip this step. Otherwise, please refer to the official download page for [Microsoft Visual Studio](https://visualstudio.microsoft.com/).

2. Install Intel® oneAPI Toolkit

SYCL backend depends on:
  - Intel® oneAPI DPC++/C++ compiler/running-time.
  - Intel® oneAPI DPC++/C++ library (oneDPL).
  - Intel® oneAPI Deep Neural Network Library (oneDNN).
  - Intel® oneAPI Math Kernel Library (oneMKL).

a. Install the toolkit

It's recommended to install the [Intel® oneAPI Toolkit](https://www.intel.com/content/www/us/en/developer/tools/oneapi/oneapi-toolkit-download.html).
Alternatively, users can install [Intel® Deep Learning Essentials](https://www.intel.com/content/www/us/en/developer/tools/oneapi/oneapi-toolkit-download.html?packages=dl-essentials&dl-essentials-os=windows&dl-win=online) + [oneDNN](https://www.intel.com/content/www/us/en/developer/tools/oneapi/onednn-download.html?operatingsystem=windows&distribution-windows=online) to provide the necessary libraries with lesser size.

Please follow the instructions for downloading and installing the Toolkit for Windows, and preferably keep the default installation values unchanged, notably the installation path *(`C:\Program Files (x86)\Intel\oneAPI` by default)*.

Following guidelines/code snippets assume the default installation values. Otherwise, please make sure the necessary changes are reflected where applicable.

b. Enable oneAPI running environment:

- Type "oneAPI" in the search bar, then open the `Intel oneAPI command prompt for Intel 64 for Visual Studio 2022` App.

- On the command prompt, enable the runtime environment with the following:
```
"C:\Program Files (x86)\Intel\oneAPI\setvars.bat" intel64
```

- if you are using Powershell, enable the runtime environment with the following:
```
cmd.exe "/K" '"C:\Program Files (x86)\Intel\oneAPI\setvars.bat" && powershell'
```

c. Verify installation

In the oneAPI command line, run the following to print the available SYCL devices:

```
sycl-ls.exe
```

There should be one or more *level-zero* GPU devices displayed as **[ext_oneapi_level_zero:gpu]**. Below is example of such output detecting an *Intel Iris Xe* GPU as a Level-zero SYCL device:

Output (example):
```
[opencl:acc:0] Intel(R) FPGA Emulation Platform for OpenCL(TM), Intel(R) FPGA Emulation Device OpenCL 1.2  [2023.16.10.0.17_160000]
[opencl:cpu:1] Intel(R) OpenCL, 11th Gen Intel(R) Core(TM) i7-1185G7 @ 3.00GHz OpenCL 3.0 (Build 0) [2023.16.10.0.17_160000]
[opencl:gpu:2] Intel(R) OpenCL Graphics, Intel(R) Iris(R) Xe Graphics OpenCL 3.0 NEO  [31.0.101.5186]
[ext_oneapi_level_zero:gpu:0] Intel(R) Level-Zero, Intel(R) Iris(R) Xe Graphics 1.3 [1.3.28044]
```

3. Install build tools

a. Download & install cmake for Windows: https://cmake.org/download/ (CMake can also be installed from Visual Studio Installer)
b. The new Visual Studio will install Ninja as default. (If not, please install it manually: https://ninja-build.org/)

### Build audio.cpp

##### Option 1: Script


In **command prompt** from the audio.cpp directory:
```sh
# Uses FP16  (better performance in most cases)
.\scripts\build_windows_sycl.bat
```
(Optional)
explicitly set VS/oneAPI locations using
--vs-dir "path" (default: "C:\Program Files\Microsoft Visual Studio\18\Community")
--oneapi-vars "path"  (default: "C:\Program Files (x86)\Intel\oneAPI\setvars.bat")

##### Option 2: CMake

On the oneAPI command line window, step into the audio.cpp main directory and run the following:

```
@call "C:\Program Files (x86)\Intel\oneAPI\setvars.bat" intel64 --force

#Inside the audio.cpp directory
cmake -S . -B build/sycl -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=icx -DCMAKE_CXX_COMPILER=icx -DENGINE_ENABLE_SYCL=ON

cmake --build build/sycl --target audiocpp_cli -j 8

```

Other targets exist

--target audiocpp_server --target audiocpp_gguf

## Runtime controls

These environment variables tune the SYCL backend.

| Variable | Default | Effect |
|---|---|---|
| `GGML_SYCL_DISABLE_GRAPH` | `0` | `1` runs every graph eagerly. Otherwise repeated graphs are recorded and replayed as SYCL command graphs. |
| `GGML_SYCL_GRAPH_EVICTION_TIMEOUT` | `10` | Seconds a recorded graph may stay unused before it is released. |
| `GGML_SYCL_FA_ONEDNN` | `1` | `0` disables oneDNN's fused attention. Long F16 flash attention then uses the TILE kernel. |
| `GGML_SYCL_FA_ONEDNN_MAX_KV` | `0` | KV length above which fused attention is skipped. `0` means no limit. |
| `GGML_SYCL_WEIGHT_F16_CACHE` | `0` | `1` keeps the F16 expansion of quantized weights used by oneDNN matmuls, up to a third of device memory and only on devices with at least 20 GiB. It trades device memory, about twice the size of those weights, for not converting them on every graph run. |
| `GGML_SYCL_DISABLE_DNN` | `0` | `1` disables oneDNN entirely. |

## Checked models

| Model | Status |
|---|---|
| YuE2 | Full song generation (AR, NAR, VAE). See [docs/models/yue2.md](../models/yue2.md). |

Other models may use ggml operators that the SYCL backend does not implement yet.

## Known issues

- With the oneAPI compiler, `kaldi_fbank_sparse_test` and `mel_spectrogram_frontend_test` fail on CPU value checks. They fail the same way on an unmodified tree built with `icx`, independent of `ENGINE_ENABLE_SYCL`.

### Windows


## Validated models

Which models have been checked on SYCL, their measurements, and the ones that do not work yet are in the [SYCL validation report](../reports/sycl_validation.md).
