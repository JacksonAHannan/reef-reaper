@echo off
rem Reef Reaper -- the playtest pace report: every run's waves the game has
rem logged (playtest\waves-v1.csv in the save folder; pacelog.lua), and its
rem choices (choices-v1.csv: take rates per card; runs with cheats left out),
rem with any folders named (a friend's playtest folder), summed up in
rem research\playtest-report.md (local) and on the console.
rem   PaceReport.cmd                    this machine's playtests
rem   PaceReport.cmd D:\friend-logs     theirs too
setlocal
cd /d "%~dp0"
set RT=runtime\love-11.5-win64
if not exist "%RT%\lovec.exe" (
  echo The bundled LOVE runtime is missing; restore the runtime folder first.
  exit /b 1
)
"%RT%\lovec.exe" tools\playtest %*
exit /b %errorlevel%
