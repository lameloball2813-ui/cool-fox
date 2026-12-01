@echo off
rem Pelican Setup: the guided setup (scripts\pelican-setup.ps1): build, game folder, the steps only you can do,
rem requirements, precompiling, then Play.
start "" powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -Command ". '%~dp0scripts\pelican-setup.ps1'"
