@echo off
rem The scaling lab: measures every creature, card and combination in the
rem game's code and writes lab\out\report.html (lab\main.lua says how).
rem   Lab.cmd            everything (the trios take hours: see below)
rem   Lab.cmd quick      everything but the trios
rem   Lab.cmd report     just rebuild the page from the last results
rem   Lab.cmd pace       refit the waves' budget table (waves.lua
rem                      BUDGET_BY_WAVE) after the ladder; prints the line
setlocal
cd /d "%~dp0"
if not exist "runtime\love-11.5-win64\lovec.exe" (
  echo The bundled LOVE runtime is missing.
  echo Restore the runtime folder or run: lovec lab all  with LOVE 11.5 from https://love2d.org/.
  exit /b 1
)
set PROCS=6
if /i "%1"=="report" (
  "runtime\love-11.5-win64\lovec.exe" lab report
) else if /i "%1"=="pace" (
  "runtime\love-11.5-win64\lovec.exe" lab pace fit %PROCS%
  exit /b %errorlevel%
) else if /i "%1"=="quick" (
  "runtime\love-11.5-win64\lovec.exe" lab quick %PROCS%
) else (
  "runtime\love-11.5-win64\lovec.exe" lab all %PROCS%
)
if exist "lab\out\report.html" start "" "lab\out\report.html"
exit /b %errorlevel%
