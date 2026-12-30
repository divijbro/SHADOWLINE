@echo off
rem Lightest graphics and the OpenGL renderer: for virtual machines and graphics problems.
cd /d "%~dp0"
start "" SHADOWLINE.exe --rendering-method gl_compatibility -- --safe-mode
