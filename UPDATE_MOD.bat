@echo off
setlocal EnableExtensions
chcp 65001 >nul
cd /d "%~dp0"

echo === Henchmen-U37 updater ===

where git >nul 2>&1
if errorlevel 1 (
    echo ERROR: Git for Windows was not found. Install Git first.
    pause
    exit /b 1
)
where tar >nul 2>&1
if errorlevel 1 (
    echo ERROR: Windows tar.exe was not found. Use Windows 10 1803 or newer.
    pause
    exit /b 1
)

git pull --ff-only
if errorlevel 1 (
    echo ERROR: git pull failed. Resolve local changes or branch divergence first.
    pause
    exit /b 1
)

set "GAME_DIR=%~1"
if not defined GAME_DIR if exist "%ProgramFiles(x86)%\Steam\steamapps\common\PAYDAY 2\payday2_win32_release.exe" set "GAME_DIR=%ProgramFiles(x86)%\Steam\steamapps\common\PAYDAY 2"
if not defined GAME_DIR if exist "%ProgramFiles%\Steam\steamapps\common\PAYDAY 2\payday2_win64_release.exe" set "GAME_DIR=%ProgramFiles%\Steam\steamapps\common\PAYDAY 2"
if not defined GAME_DIR (
    set /p "GAME_DIR=Enter the PAYDAY 2 game folder (the folder containing payday2_win32_release.exe): "
)

if not exist "%GAME_DIR%\payday2_win32_release.exe" if not exist "%GAME_DIR%\payday2_win64_release.exe" (
    echo ERROR: PAYDAY 2 executable was not found in "%GAME_DIR%".
    pause
    exit /b 1
)
if not exist "%GAME_DIR%\mods" (
    echo ERROR: "%GAME_DIR%\mods" does not exist. Install SuperBLT first.
    pause
    exit /b 1
)

for /f "usebackq delims=" %%V in ("VERSION") do set "VERSION=%%V"
set "ARCHIVE=%~dp0releases\Henchmen-U37-%VERSION%.tar.xz"
if not exist "%ARCHIVE%" (
    echo ERROR: release archive is missing: "%ARCHIVE%"
    pause
    exit /b 1
)

set "STAGE=%TEMP%\Henchmen-U37-stage-%RANDOM%-%RANDOM%"
set "DEST=%GAME_DIR%\mods\Henchmen-U37"
set "NEW_DEST=%GAME_DIR%\mods\Henchmen-U37.new"
set "BACKUP=%GAME_DIR%\mods\Henchmen-U37.previous"
mkdir "%STAGE%" >nul 2>&1

tar -xJf "%ARCHIVE%" -C "%STAGE%"
if errorlevel 1 (
    echo ERROR: release archive extraction failed.
    rmdir /s /q "%STAGE%" 2>nul
    pause
    exit /b 1
)
if not exist "%STAGE%\Henchmen-U37\mod.txt" (
    echo ERROR: extracted release does not contain a valid mod.txt.
    rmdir /s /q "%STAGE%" 2>nul
    pause
    exit /b 1
)

if exist "%NEW_DEST%" rmdir /s /q "%NEW_DEST%"
robocopy "%STAGE%\Henchmen-U37" "%NEW_DEST%" /E /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 (
    echo ERROR: could not stage the new mod files. The installed version was not changed.
    rmdir /s /q "%STAGE%" 2>nul
    pause
    exit /b 1
)

if exist "%BACKUP%" rmdir /s /q "%BACKUP%"
if exist "%DEST%" move "%DEST%" "%BACKUP%" >nul
move "%NEW_DEST%" "%DEST%" >nul
if errorlevel 1 (
    echo ERROR: could not install the staged mod.
    if exist "%BACKUP%" move "%BACKUP%" "%DEST%" >nul
    rmdir /s /q "%NEW_DEST%" 2>nul
    rmdir /s /q "%STAGE%" 2>nul
    pause
    exit /b 1
)

if exist "%BACKUP%" rmdir /s /q "%BACKUP%"
rmdir /s /q "%STAGE%" 2>nul

echo.
echo Henchmen-U37 %VERSION% was installed successfully.
echo Run UPDATE_MOD.bat again after a new main-branch commit to update the mod.
pause
exit /b 0
