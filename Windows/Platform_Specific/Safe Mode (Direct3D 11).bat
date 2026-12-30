@echo off
rem Safe mode through ANGLE (OpenGL on Direct3D 11): for virtual machines with no OpenGL 3.3 driver.
cd /d "%~dp0"
start "" SHADOWLINE.exe --rendering-method gl_compatibility --rendering-driver opengl3_angle -- --safe-mode
