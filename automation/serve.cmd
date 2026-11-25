@echo off
setlocal
cd /d "%~dp0.."

@REM  要提前安装好 conda，并按 requirements.txt 安装对应的包
@REM  conda create -n $envName python=3.11
@REM  conda activate $envName
@REM  pip install -r requirements.txt
@REM  base 改成当前机器上配置的环境名 $envName

set "CONDA_ENV=base"
set "PS1=%CD%\serve-forever.ps1"

if not exist "%PS1%" (
    echo [ERROR] serve-forever.ps1 not found in %CD%
    pause
    exit /b 1
)

call conda activate %CONDA_ENV%
if errorlevel 1 (
    echo [ERROR] failed to activate conda env: %CONDA_ENV%
    pause
    exit /b 1
)

echo [RUN] python in env [%CONDA_ENV%] -> %PS1%
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"

echo.
echo [DONE] exit code: %errorlevel%
pause