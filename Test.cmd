@echo off
setlocal
cd /d "%~dp0"
if not exist "runtime\love-11.5-win64\lovec.exe" (
  echo The bundled LOVE runtime is missing.
  echo Restore the runtime folder or run: lovec tests  with LOVE 11.5 from https://love2d.org/.
  exit /b 1
)
"runtime\love-11.5-win64\lovec.exe" tests
exit /b %errorlevel%
