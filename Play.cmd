@echo off
setlocal
cd /d "%~dp0"
if not exist "runtime\love-11.5-win64\love.exe" (
  echo The bundled LOVE runtime is missing.
  echo Restore the runtime folder or run this folder with LOVE 11.5 from https://love2d.org/.
  pause
  exit /b 1
)
"runtime\love-11.5-win64\love.exe" .
if errorlevel 1 pause
