@echo off
setlocal EnableExtensions
chcp 65001 >nul
cd /d "%~dp0"

echo === Henchmen-U37 one-time source import ===
if "%~1"=="" (
  echo Usage: IMPORT_BUILD_TO_MAIN.bat "C:\path\to\Henchmen-U37-0.10.14-alpha.zip"
  pause
  exit /b 2
)
set "ZIP=%~f1"
if not exist "%ZIP%" (
  echo ZIP not found: "%ZIP%"
  pause
  exit /b 2
)
where git >nul 2>&1
if errorlevel 1 (
  echo Git for Windows is required.
  pause
  exit /b 1
)
git remote get-url origin >nul 2>&1
if errorlevel 1 (
  echo This folder is not a clone with an origin remote.
  pause
  exit /b 1
)
for /f "delims=" %%B in ('git branch --show-current') do set "BRANCH=%%B"
if /i not "%BRANCH%"=="main" (
  echo Switch to main before importing. Current branch: %BRANCH%
  pause
  exit /b 1
)

set "STAGE=%TEMP%\Henchmen-U37-import-%RANDOM%-%RANDOM%"
mkdir "%STAGE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -LiteralPath $env:ZIP -DestinationPath $env:STAGE -Force"
if errorlevel 1 (
  echo Failed to extract ZIP.
  rmdir /s /q "%STAGE%" 2>nul
  pause
  exit /b 1
)
if not exist "%STAGE%\Henchmen-U37\mod.txt" (
  echo ZIP layout is unexpected: Henchmen-U37\mod.txt was not found.
  rmdir /s /q "%STAGE%" 2>nul
  pause
  exit /b 1
)

echo.
echo This imports the complete 0.10.14-alpha mod source into this repository.
echo Existing tracked project files with matching names will be replaced.
choice /C YN /N /M "Continue? [Y/N] "
if errorlevel 2 (
  rmdir /s /q "%STAGE%" 2>nul
  exit /b 0
)

robocopy "%STAGE%\Henchmen-U37" "%~dp0" /E /NFL /NDL /NJH /NJS /NP
if errorlevel 8 (
  echo Copy failed.
  rmdir /s /q "%STAGE%" 2>nul
  pause
  exit /b 1
)
rmdir /s /q "%STAGE%" 2>nul

git add -A
git diff --cached --quiet
if errorlevel 1 (
  git commit -m "Import Henchmen-U37 0.10.14-alpha source"
  if errorlevel 1 (
    echo Commit failed.
    pause
    exit /b 1
  )
) else (
  echo No file changes to commit.
)

git push origin main
if errorlevel 1 (
  echo Push failed. Your local import and commit are preserved.
  pause
  exit /b 1
)

echo.
echo Full 0.10.14-alpha source was pushed to origin/main.
echo Other PCs can now clone the repository and use UPDATE_MOD.bat.
pause
