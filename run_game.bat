@echo off
setlocal
set "PROJECT_DIR=%~dp0"
set "GODOT_EXE=C:\Users\Administrator\Desktop\Godot_v4.7.1-stable_mono_win64\Godot_v4.7.1-stable_mono_win64.exe"

if exist "%GODOT_EXE%" (
    start "" "%GODOT_EXE%" --path "%PROJECT_DIR%"
    exit /b 0
)

where godot4 >nul 2>nul
if %errorlevel%==0 (
    start "" godot4 --path "%PROJECT_DIR%"
    exit /b 0
)

where godot >nul 2>nul
if %errorlevel%==0 (
    start "" godot --path "%PROJECT_DIR%"
    exit /b 0
)

echo Godot 4 was not found. Open project.godot manually in Godot.
pause
exit /b 1
