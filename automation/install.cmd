@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

set "FILES=FDS-6.10.1_SMV-6.10.1_win.exe;HYSPLIT_win64U_v5.3.0.exe;SMV-6.10.5_win.exe"

for %%F in ("%FILES:;=" "%") do (
    if exist "%%~F" (
        echo [RUN] %%~F
        start "" /wait "%%~F"
        echo [DONE] %%~F  exit code: !errorlevel!
    ) else (
        echo [MISS] %%~F  -- file not found in %CD%
    )
)

echo.
echo All done.
pause