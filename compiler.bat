@echo off
REM =================================================================
REM Build Script for Window & Application Management Extension
REM Target: window.ahk (ANSI Version for CMD Compatibility)
REM =================================================================

SETLOCAL EnableExtensions

REM --- Path Configuration ---
SET SCRIPT_DIR=%~dp0
SET SOURCE_FILE=%SCRIPT_DIR%window.ahk
SET OUTPUT_DIR=%SCRIPT_DIR%dist
SET APP_NAME=WindowManager

REM --- Compiler Path Priority ---
REM 1) Project-local tools (portable)
REM 2) Default LocalAppData installation
IF EXIST "%SCRIPT_DIR%tools\Ahk2Exe.exe" (
    SET COMPILER_EXE=%SCRIPT_DIR%tools\Ahk2Exe.exe
    SET BASE_BIN=%SCRIPT_DIR%tools\AutoHotkey64.exe
) ELSE (
    SET COMPILER_EXE=%LocalAppData%\Programs\AutoHotkey\v2\Compiler\Ahk2Exe.exe
    SET BASE_BIN=%LocalAppData%\Programs\AutoHotkey\v2\AutoHotkey64.exe
)

REM --- Check: Compiler exists ---
if not exist "%COMPILER_EXE%" (
    echo [ERROR] Ahk2Exe.exe not found!
    pause
    exit /b 1
)

REM --- Check: Base executable exists ---
if not exist "%BASE_BIN%" (
    echo [ERROR] AutoHotkey64.exe ^(base^) not found!
    echo [ERROR] Expected: %BASE_BIN%
    pause
    exit /b 1
)

REM --- Check: Source file exists ---
if not exist "%SOURCE_FILE%" (
    echo [ERROR] Source file not found: %SOURCE_FILE%
    pause
    exit /b 1
)

REM --- Clean and Create Output Directory ---
echo [INFO] Cleaning old build files...
if exist "%OUTPUT_DIR%" rmdir /s /q "%OUTPUT_DIR%"
mkdir "%OUTPUT_DIR%"

REM --- Start Compilation ---
echo [INFO] Compiling %APP_NAME%...
"%COMPILER_EXE%" /in "%SOURCE_FILE%" /out "%OUTPUT_DIR%\%APP_NAME%.exe" /base "%BASE_BIN%" /compress 0 /silent

if %errorlevel% neq 0 (
    echo [ERROR] Build failed with error level: %errorlevel%
    pause
    exit /b %errorlevel%
)

REM --- Asset & Library Sync ---
echo [INFO] Syncing dependencies...

if exist "lib" (
    xcopy /e /i /y "lib" "%OUTPUT_DIR%\lib"
    echo [INFO] Packaged library directory.
)

if exist "Config.json" (
    copy /y "Config.json" "%OUTPUT_DIR%\Config.json"
    echo [INFO] Bundled Config.json.
)

echo =================================================================
echo BUILD SUCCESSFUL!
echo Output: %OUTPUT_DIR%\%APP_NAME%.exe
echo =================================================================
pause