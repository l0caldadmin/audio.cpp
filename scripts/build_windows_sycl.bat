@echo off
::  MIT license
::  Copyright (C) 2024 Intel Corporation
::  SPDX-License-Identifier: MIT

SETLOCAL EnableDelayedExpansion
SET "PRECISION=fp16"
SET "AOT_OPTION="
SET "XMX_OPTION="
SET "BUILD_DIR=build\sycl"
SET "ONEAPI_SETVARS=C:\Program Files (x86)\Intel\oneAPI\setvars.bat"
SET "VS_DIR=C:\Program Files\Microsoft Visual Studio\18\Community"

:PARSE_ARGS
IF "%~1"=="" GOTO ARGS_DONE
IF /I "%~1"=="--help" GOTO HELP
IF /I "%~1"=="fp32" GOTO ARG_FP32
IF /I "%~1"=="fp16" GOTO ARG_FP16
IF /I "%~1"=="no-xmx" GOTO ARG_NO_XMX
IF /I "%~1"=="--aot" GOTO ARG_AOT
IF /I "%~1"=="--oneapi-vars" GOTO ARG_ONEAPI_VARS
IF /I "%~1"=="--vs-dir" GOTO ARG_VS_DIR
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

:ARG_ONEAPI_VARS
IF "%~2"=="" GOTO MISSING_ONEAPI_VARS
SET "ONEAPI_VALUE=%~2"
IF "%ONEAPI_VALUE:~0,2%"=="--" GOTO MISSING_ONEAPI_VARS
SET "ONEAPI_SETVARS=%~2"
SHIFT
GOTO NEXT_ARG

:ARG_VS_DIR
IF "%~2"=="" GOTO MISSING_VS_DIR
SET "VS_VALUE=%~2"
IF "%VS_VALUE:~0,2%"=="--" GOTO MISSING_VS_DIR
SET "VS_DIR=%~2"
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
GOTO PRINT_USAGE

:MISSING_ONEAPI_VARS
SET "ARG_ERROR=1"
echo Error: --oneapi-vars requires a path to setvars.bat
GOTO PRINT_USAGE

:MISSING_VS_DIR
SET "ARG_ERROR=1"
echo Error: --vs-dir requires a path to the Visual Studio installation
GOTO PRINT_USAGE

:PRINT_USAGE
echo Usage: build_windows_sycl.bat [fp16^|fp32] [no-xmx] [--aot aot_flags] [--oneapi-vars path] [--vs-dir path] [--help]
echo.
echo Options:
echo   fp16                Build with FP16 precision ^(default^)
echo   fp32                Build with FP32 precision
echo   no-xmx              Disable XMX ^(DPAS^) support
echo   --aot               Set SYCL AOT device architecture, e.g. arl-h,acm-g10,bmg-g21 or bmg-g21
echo   --oneapi-vars       Path to Intel oneAPI setvars.bat ^(default: "C:\Program Files (x86)\Intel\oneAPI\setvars.bat"^)
echo   --vs-dir            Path to Visual Studio installation directory ^(e.g. "C:\Program Files\Microsoft Visual Studio\18\Community"^)
echo   --help              Print this help message
IF "%ARG_ERROR%"=="1" exit /B 1
exit /B 0

:ARGS_DONE

IF NOT "%VS_DIR%"=="" (
    IF NOT "%VS_DIR:~-1%"=="\" SET "VS_DIR=%VS_DIR%\"
    SET "VSINSTALLDIR=!VS_DIR!"
    echo Using Visual Studio installation: "!VSINSTALLDIR!"
    IF EXIST "!VSINSTALLDIR!VC\Auxiliary\Build\vcvars64.bat" (
        call "!VSINSTALLDIR!VC\Auxiliary\Build\vcvars64.bat"
        if !errorlevel! neq 0 goto ERROR
    ) ELSE (
        echo Error: vcvars64.bat not found under "!VSINSTALLDIR!VC\Auxiliary\Build\"
        echo set with --vs-dir "vs_root_folder_path"
        exit /B 1
    )
)

IF NOT EXIST "%ONEAPI_SETVARS%" (
    echo Error: Intel oneAPI setvars.bat not found at "%ONEAPI_SETVARS%"
    echo set with --one-api-vars "path_to_vars.bat"
    exit /B 1
)

call "%ONEAPI_SETVARS%" intel64 --force
if %errorlevel% neq 0 goto ERROR

:: Fallback if setvars.bat skipped MSVC library paths
IF "%VSINSTALLDIR%"=="" GOTO CHECK_PRECISION
echo "!LIB!" | findstr /I /L "VC\Tools\MSVC" >nul
if errorlevel 1 (
    if exist "!VSINSTALLDIR!VC\Auxiliary\Build\vcvars64.bat" (
        call "!VSINSTALLDIR!VC\Auxiliary\Build\vcvars64.bat"
        if !errorlevel! neq 0 goto ERROR
    )
)

:CHECK_PRECISION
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
