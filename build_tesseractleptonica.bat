@echo off
setlocal

rem Build Tesseract and Leptonica (x64, Release) plus static image dependencies.
rem Existing ZIP archives and extracted source directories are reused.
rem Run from a Visual Studio x64 developer environment, or make vsvars64.bat
rem available on PATH as in the original script.

set "ROOT_DIR=%CD%"
set "BUILD_ROOT=%ROOT_DIR%\build"
if not exist "%BUILD_ROOT%" mkdir "%BUILD_ROOT%"
if errorlevel 1 goto :error

cd /d "%BUILD_ROOT%" || goto :error
set "INSTALL_DIR=%CD%"
set "OUT_INCLUDE_DIR=%INSTALL_DIR%\include"
set "OUT_LIB_DIR=%INSTALL_DIR%\lib"

if not exist "%OUT_INCLUDE_DIR%" mkdir "%OUT_INCLUDE_DIR%"
if errorlevel 1 goto :error
if not exist "%OUT_LIB_DIR%" mkdir "%OUT_LIB_DIR%"
if errorlevel 1 goto :error
if not exist "%INSTALL_DIR%\bin" mkdir "%INSTALL_DIR%\bin"
if errorlevel 1 goto :error

rem Initialize the MSVC x64 environment.
call vsvars64.bat
if errorlevel 1 goto :error

rem CMake/MSVC dependency search paths.
set "INCLUDE=%OUT_INCLUDE_DIR%;%INCLUDE%"
set "LIB=%OUT_LIB_DIR%;%LIB%"
set "TESSDATA_PREFIX=%INSTALL_DIR%\share\tesseract\tessdata"

rem ---------------------------------------------------------------------------
rem zlib 1.3.1 - STATIC
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "zlib131.zip" (
    curl -fL --retry 3 -o "zlib131.zip" "https://zlib.net/zlib131.zip"
    if errorlevel 1 goto :error
)
if not exist "zlib-1.3.1" (
    "c:\Program Files\Git\usr\bin\unzip.exe" -o "zlib131.zip"
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\zlib-1.3.1" || goto :error
cmake -S . -B build ^
  -DCMAKE_INSTALL_PREFIX="%INSTALL_DIR%" ^
  -DCMAKE_PREFIX_PATH="%INSTALL_DIR%" ^
  -DBUILD_SHARED_LIBS=OFF ^
  -DZLIB_BUILD_TESTING=OFF ^
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
if errorlevel 1 goto :error

cmake --build build --config Release --target zlibstatic
if errorlevel 1 goto :error

copy /y "build\zconf.h" "%OUT_INCLUDE_DIR%\zconf.h"
if errorlevel 1 goto :error
copy /y "zlib.h" "%OUT_INCLUDE_DIR%\zlib.h"
if errorlevel 1 goto :error
copy /y "zutil.h" "%OUT_INCLUDE_DIR%\zutil.h"
if errorlevel 1 goto :error
copy /y "build\Release\zlibstatic.lib" "%OUT_LIB_DIR%\zlibstatic.lib"
if errorlevel 1 goto :error

rem ---------------------------------------------------------------------------
rem libpng 1.6.40 - STATIC
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "lpng1640.zip" (
    curl -fL --retry 3 -o "lpng1640.zip" "https://downloads.sourceforge.net/project/libpng/libpng16/1.6.40/lpng1640.zip"
    if errorlevel 1 goto :error
)
if not exist "lpng1640" (
    "c:\Program Files\Git\usr\bin\unzip.exe" -o "lpng1640.zip"
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\lpng1640" || goto :error
cmake -S . -B build ^
  -DCMAKE_INSTALL_PREFIX="%INSTALL_DIR%" ^
  -DCMAKE_PREFIX_PATH="%INSTALL_DIR%" ^
  -DPNG_SHARED=OFF ^
  -DPNG_STATIC=ON ^
  -DPNG_TESTS=OFF ^
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
if errorlevel 1 goto :error

cmake --build build --config Release --target install
if errorlevel 1 goto :error

rem ---------------------------------------------------------------------------
rem IJG JPEG 9e - STATIC
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "jpegsr9e.zip" (
    curl -fL --retry 3 -o "jpegsr9e.zip" "https://www.ijg.org/files/jpegsr9e.zip"
    if errorlevel 1 goto :error
)
if not exist "jpeg-9e" (
    "c:\Program Files\Git\usr\bin\unzip.exe" -o "jpegsr9e.zip"
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\jpeg-9e" || goto :error
nmake /f makefile.vs setup-v17
if errorlevel 1 goto :error
msbuild jpeg.sln /m /p:Configuration=Release /p:Platform=x64
if errorlevel 1 goto :error

copy /y "j*.h" "%OUT_INCLUDE_DIR%\"
if errorlevel 1 goto :error
copy /y "Release\x64\jpeg.lib" "%OUT_LIB_DIR%\jpeg.lib"
if errorlevel 1 goto :error

rem ---------------------------------------------------------------------------
rem libtiff 4.6.0 - STATIC
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "tiff-4.6.0.zip" (
    curl -fL --retry 3 -o "tiff-4.6.0.zip" "https://download.osgeo.org/libtiff/tiff-4.6.0.zip"
    if errorlevel 1 goto :error
)
if not exist "tiff-4.6.0" (
    "c:\Program Files\Git\usr\bin\unzip.exe" -o "tiff-4.6.0.zip"
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\tiff-4.6.0" || goto :error
cmake -S . -B build ^
  -DCMAKE_INSTALL_PREFIX="%INSTALL_DIR%" ^
  -DCMAKE_PREFIX_PATH="%INSTALL_DIR%" ^
  -DBUILD_SHARED_LIBS=OFF ^
  -Dtiff-tools=OFF ^
  -Dtiff-tests=OFF ^
  -Dtiff-contrib=OFF ^
  -Dtiff-docs=OFF ^
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
if errorlevel 1 goto :error

cmake --build build --config Release --target install
if errorlevel 1 goto :error

rem ---------------------------------------------------------------------------
rem Leptonica - MASTER, DLL
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "leptonica\.git" (
    git clone --depth 1 https://github.com/DanBloomberg/leptonica.git
    if errorlevel 1 goto :error
) else (
    git -C "leptonica" pull --ff-only
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\leptonica" || goto :error
cmake -S . -B build ^
  -DCMAKE_INSTALL_PREFIX="%INSTALL_DIR%" ^
  -DCMAKE_PREFIX_PATH="%INSTALL_DIR%" ^
  -DBUILD_PROG=OFF ^
  -DSW_BUILD=OFF ^
  -DBUILD_SHARED_LIBS=ON ^
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION_RELEASE=ON
if errorlevel 1 goto :error

cmake --build build --config Release --target install
if errorlevel 1 goto :error

rem ---------------------------------------------------------------------------
rem Tesseract - MASTER, DLL
rem ---------------------------------------------------------------------------
cd /d "%INSTALL_DIR%" || goto :error
if not exist "tesseract\.git" (
    git clone --depth 1 https://github.com/tesseract-ocr/tesseract.git
    if errorlevel 1 goto :error
) else (
    git -C "tesseract" pull --ff-only
    if errorlevel 1 goto :error
)

cd /d "%INSTALL_DIR%\tesseract" || goto :error
cmake -S . -B build ^
  -DCMAKE_INSTALL_PREFIX="%INSTALL_DIR%" ^
  -DCMAKE_PREFIX_PATH="%INSTALL_DIR%" ^
  -DLeptonica_DIR="%INSTALL_DIR%\lib\cmake\leptonica" ^
  -DBUILD_TRAINING_TOOLS=OFF ^
  -DSW_BUILD=OFF ^
  -DOPENMP_BUILD=OFF ^
  -DBUILD_SHARED_LIBS=ON ^
  -DENABLE_LTO=ON
if errorlevel 1 goto :error

cmake --build build --config Release --target install
if errorlevel 1 goto :error

echo.
echo BUILD COMPLETED SUCCESSFULLY.
echo Install directory: "%INSTALL_DIR%"
exit /b 0

:error
set "BUILD_ERROR=%ERRORLEVEL%"
if "%BUILD_ERROR%"=="0" set "BUILD_ERROR=1"
echo.
echo BUILD FAILED. Error level: %BUILD_ERROR%
exit /b %BUILD_ERROR%
