@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
    python "%~dp0build_for_class.py"
) else (
    py -3 "%~dp0build_for_class.py"
)
pause
