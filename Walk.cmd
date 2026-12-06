@echo off
rem Reef Reaper -- the screen walk: whole runs of every creature played
rem through the game's real screens (every key and click its pick, shop and
rem tide screens take, drawn each frame), the fights skipped. Any error, or
rem a run that does not win, fails it (exit 1). It walks the last commit
rem (git archive of HEAD), as Package.cmd builds it: run it before a release.
rem   Walk.cmd           two runs a creature
rem   Walk.cmd 1         one run a creature
rem   set WALK_OLD_BOSSES=1  first, for the old eel and squid bosses in
rem                      place of the gulper and the Dread Squid
rem   set WALK_FRESH=1   first, for runs on a new profile (its systems still
rem                      to open; without it every system is open)
rem   set WALK_LANG=qps  first, to walk in the pseudo-language (lang/README.md);
rem                      any key missing from lang/en.lua fails it
rem (tools\walk: the harness and the walk itself; its own save folder.)
setlocal
cd /d "%~dp0"
set RT=runtime\love-11.5-win64
if not exist "%RT%\lovec.exe" (
  echo The bundled LOVE runtime is missing; restore the runtime folder first.
  exit /b 1
)
set W=%TEMP%\reef-reaper-walk
if exist "%W%" rmdir /s /q "%W%"
mkdir "%W%" || exit /b 1
git archive --format=tar -o "%W%\game.tar" HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets || exit /b 1
tar -xf "%W%\game.tar" -C "%W%" || exit /b 1
del "%W%\game.tar"
move /y "%W%\main.lua" "%W%\gamemain.lua" >nul || exit /b 1
del "%W%\conf.lua"
copy /y tools\walk\*.lua "%W%\" >nul || exit /b 1
set WALK_SEEDS=%1
if "%WALK_SEEDS%"=="" set WALK_SEEDS=2
"%RT%\lovec.exe" "%W%"
exit /b %errorlevel%
