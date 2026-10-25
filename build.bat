@echo off
REM =================================================================
REM Build WindowManager.exe from WindowManager.ahk into dist\
REM (ASCII only for CMD compatibility)
REM =================================================================

SETLOCAL EnableExtensions

REM --- Path Configuration ---
SET SCRIPT_DIR=%~dp0
SET SOURCE_FILE=%SCRIPT_DIR%WindowManager.ahk
SET OUTPUT_DIR=%SCRIPT_DIR%dist
SET APP_NAME=WindowManager
SET ICON_FILE=%SCRIPT_DIR%assets\app.ico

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

REM --- Stop running instance so the exe can be replaced ---
tasklist /fi "imagename eq %APP_NAME%.exe" 2>nul | find /i "%APP_NAME%.exe" >nul
if %errorlevel% equ 0 (
    echo [INFO] Stopping running %APP_NAME%.exe...
    taskkill /im "%APP_NAME%.exe" /f >nul 2>&1
    timeout /t 1 /nobreak >nul
)

REM --- Prepare Output Directory (keep user Config.json and backups) ---
if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"
if exist "%OUTPUT_DIR%\%APP_NAME%.exe" del /f /q "%OUTPUT_DIR%\%APP_NAME%.exe"
if exist "%OUTPUT_DIR%\%APP_NAME%.exe" (
    echo [ERROR] Cannot replace %OUTPUT_DIR%\%APP_NAME%.exe - is it still running?
    pause
    exit /b 1
)
REM #Include files are embedded in the exe; a lib copy only causes confusion.
if exist "%OUTPUT_DIR%\lib" rmdir /s /q "%OUTPUT_DIR%\lib"

REM --- Start Compilation ---
echo [INFO] Compiling %APP_NAME%...
SET ICON_ARG=
if exist "%ICON_FILE%" SET ICON_ARG=/icon "%ICON_FILE%"
"%COMPILER_EXE%" /in "%SOURCE_FILE%" /out "%OUTPUT_DIR%\%APP_NAME%.exe" /base "%BASE_BIN%" %ICON_ARG% /compress 0 /silent

if %errorlevel% neq 0 (
    echo [ERROR] Build failed with error level: %errorlevel%
    pause
    exit /b %errorlevel%
)

REM The icon is embedded in the exe; an assets copy is not needed.
if exist "%OUTPUT_DIR%\assets" rmdir /s /q "%OUTPUT_DIR%\assets"

if exist "%OUTPUT_DIR%\Config.json" (
    echo [INFO] Kept existing %OUTPUT_DIR%\Config.json ^(not overwritten^).
    fc /b "%SCRIPT_DIR%Config.json" "%OUTPUT_DIR%\Config.json" >nul 2>&1
    if errorlevel 1 echo [WARN] dist\Config.json differs from Config.json in the project root.
) else (
    copy /y "%SCRIPT_DIR%Config.json" "%OUTPUT_DIR%\Config.json" >nul
    echo [INFO] Bundled Config.json.
)

echo =================================================================
echo BUILD SUCCESSFUL!
echo Output: %OUTPUT_DIR%\%APP_NAME%.exe
echo =================================================================
pause
