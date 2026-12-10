@echo off
rem Result comparison viewer.
rem  - Double-click: opens the last used folder.
rem  - Drag a folder that contains result folders (r1, r2, ...) onto this file to open it.
rem  - Python: PYPSA_PYTHONW env var > conda pypsa_env > pythonw on PATH
if defined PYPSA_PYTHONW (set "PYW=%PYPSA_PYTHONW%") else set "PYW=C:\ProgramData\anaconda3\envs\pypsa_env\pythonw.exe"
if not exist "%PYW%" set "PYW=pythonw"
set "VIEWER=%~dp0compare_results_viewer.py"
if not exist "%VIEWER%" if defined PYPSA_HOME set "VIEWER=%PYPSA_HOME%\compare_results_viewer.py"
for %%I in ("%VIEWER%") do set "PYTHONPATH=%%~dpI"
if "%~1"=="" (
    start "" "%PYW%" "%VIEWER%"
) else (
    start "" "%PYW%" "%VIEWER%" "%~1"
)
