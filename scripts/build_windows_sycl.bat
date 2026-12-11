@echo off
::  MIT license
::  Copyright (C) 2024 Intel Corporation
::  SPDX-License-Identifier: MIT

SETLOCAL
SET "PRECISION=fp16"
SET "AOT_OPTION="
SET "XMX_OPTION="
SET "BUILD_DIR=build\sycl"

:PARSE_ARGS
IF "%~1"=="" GOTO ARGS_DONE
IF /I "%~1"=="--help" GOTO HELP
IF /I "%~1"=="fp32" GOTO ARG_FP32
IF /I "%~1"=="fp16" GOTO ARG_FP16
IF /I "%~1"=="no-xmx" GOTO ARG_NO_XMX
IF /I "%~1"=="--aot" GOTO ARG_AOT
GOTO INVALID_ARG

:ARG_FP32
SET "PRECISION=fp32"
GOTO NEXT_ARG

:ARG_FP16
SET "PRECISION=fp16"
GOTO NEXT_ARG

:ARG_NO_XMX
SET "XMX_OPTION=-DGGML_SYCL_SUPPORT_XMX=OFF"
GOTO NEXT_ARG

:ARG_AOT
IF "%~2"=="" GOTO MISSING_AOT
SET "AOT_VALUE=%~2"
IF "%AOT_VALUE:~0,2%"=="--" GOTO MISSING_AOT
SET "AOT_OPTION=-DGGML_SYCL_DEVICE_ARCH=%~2"
SHIFT
GOTO NEXT_ARG

:NEXT_ARG
SHIFT
GOTO PARSE_ARGS

:HELP
SET "ARG_ERROR=0"
GOTO PRINT_USAGE

:INVALID_ARG
SET "ARG_ERROR=1"
echo Error: unknown option '%~1'
GOTO PRINT_USAGE

:MISSING_AOT
SET "ARG_ERROR=1"
echo Error: --aot requires aot_flags

:PRINT_USAGE
echo Usage: win-build-sycl-audiocpp.bat [fp16^|fp32] [no-xmx] [--aot aot_flags] [--help]
echo.
echo Options:
echo   fp16      Build with FP16 precision ^(default^)
echo   fp32      Build with FP32 precision
echo   no-xmx    Disable XMX ^(DPAS^) support
echo   --aot     Set SYCL AOT device architecture, e.g. arl-h,acm-g10,bmg-g21 or bmg-g21
echo   --help    Print this help message
IF "%ARG_ERROR%"=="1" exit /B 1
exit /B 0

:ARGS_DONE

@call "C:\Program Files (x86)\Intel\oneAPI\setvars.bat" intel64 --force
if %errorlevel% neq 0 goto ERROR

IF /I "%PRECISION%"=="fp16" (
    SET "FP16_OPTION=-DGGML_SYCL_F16=ON"
) ELSE (
    SET "FP16_OPTION=-DGGML_SYCL_F16=OFF"
)

:: Configure CMake for audio.cpp SYCL backend
cmake -S . -B %BUILD_DIR% -G "Ninja" ^
    -DCMAKE_BUILD_TYPE=Release ^
    -DCMAKE_C_COMPILER=icx ^
    -DCMAKE_CXX_COMPILER=icx ^
    -DENGINE_ENABLE_SYCL=ON ^
    -DGGML_SYCL=ON ^
    %FP16_OPTION% ^
    %XMX_OPTION% ^
    %AOT_OPTION%
if %errorlevel% neq 0 goto ERROR

:: Build only the audiocpp_cli target
cmake --build %BUILD_DIR% --target audiocpp_cli -j
if %errorlevel% neq 0 goto ERROR

echo.
echo Build succeeded! Binary located in: %BUILD_DIR%
exit /B 0

:ERROR
echo Command error: %errorlevel%
exit /B %errorlevel%