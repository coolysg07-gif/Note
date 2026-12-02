@echo off
rem Close the Godot editor first (it overwrites export settings). See build_android.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_android.ps1"
pause
