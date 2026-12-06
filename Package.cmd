@echo off
rem Reef Reaper -- build the playtest downloads from the last commit.
rem   dist\reef-reaper.love           the game for any OS with LOVE 11.5
rem   dist\ReefReaper-windows.zip     unzip and run ReefReaper.exe (no install)
rem Only committed files go in (git archive of HEAD): the root .lua files,
rem lang\*.lua and assets\. Commit first; uncommitted changes are left out on
rem purpose.
setlocal
cd /d "%~dp0"
set RT=runtime\love-11.5-win64
if not exist "%RT%\love.exe" (
  echo The bundled LOVE runtime is missing; restore the runtime folder first.
  exit /b 1
)
if exist dist rmdir /s /q dist
mkdir dist\ReefReaper || exit /b 1

git archive --format=zip -o dist\reef-reaper.love HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets || exit /b 1

rem A fused build: love.exe with the game appended runs the game directly.
copy /b "%RT%\love.exe" + dist\reef-reaper.love dist\ReefReaper\ReefReaper.exe >nul || exit /b 1
copy "%RT%\*.dll" dist\ReefReaper\ >nul || exit /b 1
copy "%RT%\license.txt" dist\ReefReaper\LOVE-license.txt >nul || exit /b 1

rem Text shaping (text.lua), when its libraries are built (tools\shaping\build.ps1;
rem not committed): the DLLs, the Noto fonts and their licences beside the exe.
set SHAPE=runtime\shaping
if exist "%SHAPE%\harfbuzz.dll" (
  copy "%SHAPE%\*.dll" dist\ReefReaper\ >nul || exit /b 1
  xcopy /i /q "%SHAPE%\fonts" dist\ReefReaper\fonts >nul || exit /b 1
  xcopy /i /q "%SHAPE%\licenses" dist\ReefReaper\licenses >nul || exit /b 1
)

powershell -NoProfile -Command "Compress-Archive -Path 'dist\ReefReaper' -DestinationPath 'dist\ReefReaper-windows.zip'" || exit /b 1
echo Built dist\reef-reaper.love and dist\ReefReaper-windows.zip
exit /b 0
