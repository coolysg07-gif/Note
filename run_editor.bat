@echo off
set GODOT=%~dp0..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe
start "" "%GODOT%" --path "%~dp0" -e
