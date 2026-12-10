@echo off
rem Analysis Window viewer.
rem  - In the project folder: opens the last used result folder.
rem  - Copied into a result folder: opens that folder.
rem  - Drag a result folder onto this file to open it.
rem  - Python: PYPSA_PYTHON env var > conda pypsa_env > python on PATH
if defined PYPSA_PYTHON (set "PY=%PYPSA_PYTHON%") else set "PY=C:\ProgramData\anaconda3\envs\pypsa_env\python.exe"
if not exist "%PY%" set "PY=python"
set "VIEWER=%~dp0analysis_window_viewer.py"
set "TARGET=%~1"
if not exist "%VIEWER%" (
    if not defined PYPSA_HOME (
        echo [ERROR] analysis_window_viewer.py not found. Set PYPSA_HOME to the PyPSA_GESI folder.
        pause
        exit /b 1
    )
    set "VIEWER=%PYPSA_HOME%\analysis_window_viewer.py"
    if "%~1"=="" set "TARGET=%~dp0."
)
for %%I in ("%VIEWER%") do set "PYTHONPATH=%%~dpI"
if "%TARGET%"=="" (
    "%PY%" "%VIEWER%"
) else (
    "%PY%" "%VIEWER%" "%TARGET%"
)
if errorlevel 1 pause
