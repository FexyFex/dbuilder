echo off

setlocal enabledelayedexpansion

set "script_dir=%~dp0" 
set "progname=dbuilder"
set "path_to_d_compiler=%script_dir%tools\compiler\windows\bin\ldc2.exe"

echo ===START: CLEANING AND SETUP===
rem To circumvent dependency hell we download all necessary tools 
rem that were too big for the git project here.
rem We begin with the LDC2 compiler. D does not have a standardized compiler, so it is
rem important that we download the correct compiler automatically.
if not exist "%path_to_d_compiler%" (
    if not exist "%script_dir%tools\compiler" (
        mkdir "%script_dir%tools\compiler"
    )
    echo DOWNLOADING LDC2 COMPILER

    set "ldc_zip=%script_dir%tools\compiler\ldc2_windows.7z"
    echo !ldc_zip!
    curl -L --retry 3 "https://github.com/ldc-developers/ldc/releases/download/v1.42.0/ldc2-1.42.0-windows-x64.7z" -o "!ldc_zip!"
    "%script_dir%tools\7zip\7z.exe" x "!ldc_zip!" -o"%script_dir%tools\compiler"
    move "%script_dir%tools\compiler\ldc2-1.42.0-windows-x64" "%script_dir%tools\compiler\windows"
    del "!ldc_zip!"

    echo LDC2 COMPILER DOWNLOADED
)

if exist "%script_dir%%progname%.exe" (
    del "%script_dir%%progname%.exe" >nul 2>&1
    del "%script_dir%%progname%.pdb" >nul 2>&1
    echo REMOVED BINARIES
)
echo ===END: CLEANING AND SETUP===
echo.

echo ===START: COMPILING SOURCE CODE===
set "src="
for /R "%script_dir%src" %%F in (*.d) do (
    set "src=!src! "%%F""
)

set "debugargs="
set "debugargs=-O3"
if "%~1"=="debug" (
    set "debugargs=-g --gc -O0 -disable-inlining --d-debug"
)

"%path_to_d_compiler%"^
 -static !src! !debugargs!^
 -of="%script_dir%%progname%.exe"

del "%script_dir%*.obj" 2>nul

if exist "%script_dir%%progname%.exe" (
    echo COMPILATION SUCCESSFUL
) else (
    echo COMPILATION FAILED -- exiting...
)
echo ===END: COMPILING SOURCE CODE===
echo.

if "%~1"=="debug" (
    echo RUNNING DEBUGGER
    cd "%script_dir%"
    "%script_dir%tools\remedybg\remedybg.exe" "%script_dir%%progname%.exe"
    cd "%script_dir%src"
)

endlocal
