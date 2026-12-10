@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
  python "%~dp0apply_features.py"
) else (
  py -3 "%~dp0apply_features.py"
)
pause
