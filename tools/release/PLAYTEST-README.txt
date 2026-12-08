REEF REAPER: PLAYTEST BUILD {VERSION}

An early build from Ulysses Bloom Studios, for testing. It is not the finished
game, so expect rough edges.

To play: run ReefReaper.exe. On macOS or Linux, open reef-reaper.love with
LOVE 11.5 (https://love2d.org/).


THE LOGS

The game writes down how each run went, on your computer only; it sends
nothing by itself. A run is written down when it ends in a death or a win (a
run you leave to continue later is written when it ends). The logs are in the
game's save folder:

  playtest         a folder of .csv files, which grows run after run
  lastrun.txt      your last run
  crash-....txt    only if the game ever crashed

All are plain text. The save folder is here:

  Windows, with ReefReaper.exe       %APPDATA%\reef-reaper
      (press Windows+R, paste that and press Enter)
  Windows, with reef-reaper.love     %APPDATA%\LOVE\reef-reaper
  macOS                              ~/Library/Application Support/LOVE/reef-reaper
      (in Finder: Go, Go to Folder, paste that)
  Linux                              ~/.local/share/love/reef-reaper


WHAT TO SEND

Zip the playtest folder (on Windows: right-click it, Compress to ZIP file, or
Send to, Compressed folder). Send the zip, with lastrun.txt and any crash
files, to the person who gave you this build.

A few words help as much as the files: what happened, what felt unfair or
unclear, and whether you played on the keyboard or a controller.


THE F1 CHEATS

Playtest builds have developer cheats; F1 turns them on. Please play without
them unless you are asked to use them: they can change your saved progress,
and runs played with them are left out of our figures.
