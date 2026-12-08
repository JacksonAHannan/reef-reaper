@echo off
rem Reef Reaper -- build the downloads from the last commit.
rem   Package.cmd              a store release: no F1 cheats (build.lua release)
rem   Package.cmd playtest     a playtest build: the F1 cheats, its commit in
rem                            its version, and PLAYTEST-README.txt for testers
rem   Package.cmd steam        the store release with luasteam.dll and
rem                            steam_api64.dll beside the exe, from
rem                            vendor\steam (not committed); dist\ReefReaper
rem                            is what goes to Steam
rem   dist\reef-reaper.love           the game for any OS with LOVE 11.5
rem   dist\ReefReaper-windows.zip     unzip and run ReefReaper.exe (no install)
rem Only committed files go in (git archive of HEAD): the root .lua files,
rem lang\*.lua, assets\ and THIRD-PARTY-NOTICES.txt. Commit first; uncommitted
rem changes are left out on purpose. The release's own steps are in
rem tools\release: shaping.ps1 (refuses a build that needs text shaping's
rem libraries and fonts and has not got them), steam.ps1 (the same for the Steam
rem libraries), stage.ps1 (the release flag, the testers' note, the exe's icon
rem and file properties; it downloads rcedit once, into runtime\tools) and
rem check.ps1 (checks what was built).
setlocal
cd /d "%~dp0"
set KIND=%~1
if "%KIND%"=="" set KIND=release
if /i not "%KIND%"=="release" if /i not "%KIND%"=="playtest" if /i not "%KIND%"=="steam" (
  echo Usage: Package.cmd [release ^| playtest ^| steam]
  exit /b 1
)
set PS=powershell -NoProfile -ExecutionPolicy Bypass -File
set RT=runtime\love-11.5-win64
if not exist "%RT%\love.exe" (
  echo The bundled LOVE runtime is missing; restore the runtime folder first.
  exit /b 1
)
if exist dist rmdir /s /q dist
mkdir dist\ReefReaper || exit /b 1

git archive --format=zip -o dist\reef-reaper.love HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets THIRD-PARTY-NOTICES.txt || exit /b 1

rem Text shaping (text.lua) is off today and then nothing more is needed. A build
rem that switches it on, or offers a shaped language, is refused here unless
rem runtime\shaping holds its DLLs, the four Noto fonts and their licences
rem (tools\release\shaping.ps1 says what is missing).
%PS% tools\release\shaping.ps1 -Love dist\reef-reaper.love -Shape runtime\shaping || goto :refused

rem The Steam build: refused unless vendor\steam holds both libraries.
if /i "%KIND%"=="steam" (
  %PS% tools\release\steam.ps1 -From vendor\steam || goto :refused
)

rem The kind of build into the .love, the notices beside the exe, and a copy of
rem love.exe with the game's icon and file properties (dist\stub.exe).
%PS% tools\release\stage.ps1 -Kind %KIND% -Love dist\reef-reaper.love -Engine "%RT%\love.exe" -Exe dist\stub.exe -Notices dist\ReefReaper\THIRD-PARTY-NOTICES.txt || exit /b 1

rem A fused build: LOVE's exe with the game appended runs the game directly.
copy /b dist\stub.exe + dist\reef-reaper.love dist\ReefReaper\ReefReaper.exe >nul || exit /b 1
del dist\stub.exe
copy "%RT%\*.dll" dist\ReefReaper\ >nul || exit /b 1
copy "%RT%\license.txt" dist\ReefReaper\LOVE-license.txt >nul || exit /b 1

rem Steam's two libraries, and the notices of what luasteam is built with. Never
rem steam_appid.txt: that is for development only (check.ps1 looks for it).
if /i "%KIND%"=="steam" (
  copy vendor\steam\luasteam.dll dist\ReefReaper\ >nul || exit /b 1
  copy vendor\steam\steam_api64.dll dist\ReefReaper\ >nul || exit /b 1
  copy tools\release\MinGW-w64-license.txt dist\ReefReaper\ >nul || exit /b 1
)

rem Text shaping (text.lua), when its libraries are built (tools\shaping\build.ps1;
rem not committed): the DLLs, the Noto fonts and their licences beside the exe.
set SHAPE=runtime\shaping
if exist "%SHAPE%\harfbuzz.dll" (
  copy "%SHAPE%\*.dll" dist\ReefReaper\ >nul || exit /b 1
  xcopy /i /q "%SHAPE%\fonts" dist\ReefReaper\fonts >nul || exit /b 1
  xcopy /i /q "%SHAPE%\licenses" dist\ReefReaper\licenses >nul || exit /b 1
)

powershell -NoProfile -Command "Compress-Archive -Path 'dist\ReefReaper' -DestinationPath 'dist\ReefReaper-windows.zip'" || exit /b 1
%PS% tools\release\check.ps1 -Kind %KIND% || exit /b 1
echo Built dist\reef-reaper.love and dist\ReefReaper-windows.zip (%KIND%)
exit /b 0

:refused
rem (dist holds only the .love by now: not a build to hand out.)
if exist dist rmdir /s /q dist
exit /b 1
