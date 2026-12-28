@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

where git >nul 2>&1
if errorlevel 1 (
  echo Git for Windows is required.
  pause
  exit /b 1
)

git pull --ff-only origin main
if errorlevel 1 (
  echo Update failed. Check your network and local changes.
  pause
  exit /b 1
)

echo Henchmen-U37 updated from origin/main.
pause
