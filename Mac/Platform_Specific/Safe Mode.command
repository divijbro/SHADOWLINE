#!/bin/bash
# Lightest graphics and the OpenGL renderer: for virtual machines and graphics problems.
cd "$(dirname "$0")" && exec ./SHADOWLINE.app/Contents/MacOS/SHADOWLINE --rendering-method gl_compatibility -- --safe-mode
