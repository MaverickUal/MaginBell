@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
 python "%~dp0prepare_existing.py"
) else (
 py -3 "%~dp0prepare_existing.py"
)
pause
