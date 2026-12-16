@echo off
cd /d "%~dp0"
set "chapter=1"
if "%~1"=="2" set "chapter=2"
if "%~1"=="3" set "chapter=3"
if exist Leviathan.exe (
    Leviathan.exe -- --solo --chapter=%chapter%
) else (
    godot --path game -- --solo --chapter=%chapter%
)
