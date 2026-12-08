@echo off
rem Reef Reaper -- the frame benchmark: the last commit's game (git archive
rem of HEAD) in representative scenes, timed frame by frame (tools\bench\main.lua
rem says what it measures and its switches). Close the game and other heavy
rem work first; compare builds alternately, more than once.
rem   Bench.cmd                       every scene
rem   Bench.cmd label swarm_built     one labelled run of one scene
rem   Bench.cmd label late_           the late scenes (W79), a bot's deep runs
setlocal
cd /d "%~dp0"
set RT=runtime\love-11.5-win64
if not exist "%RT%\lovec.exe" (
  echo The bundled LOVE runtime is missing; restore the runtime folder first.
  exit /b 1
)
set B=%TEMP%\reef-reaper-bench
if exist "%B%" rmdir /s /q "%B%"
mkdir "%B%" || exit /b 1
git archive --format=tar -o "%B%\game.tar" HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets || exit /b 1
tar -xf "%B%\game.tar" -C "%B%" || exit /b 1
del "%B%\game.tar"
move /y "%B%\main.lua" "%B%\gamemain.lua" >nul || exit /b 1
del "%B%\conf.lua"
copy /y tools\bench\*.lua "%B%\" >nul || exit /b 1
rem (the late scenes' player: the balance bot; tools\bench\main.lua)
git show HEAD:bot/main.lua > "%B%\botmain.lua" || exit /b 1
"%RT%\lovec.exe" "%B%" %*
exit /b %errorlevel%
