echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 to play Eye of the Beholder III: Assault on Myth Drannor
echo Press 2 to play Eye of the Beholder III: Assault on Myth Drannor with ASE
echo.
echo All Seeing Eye (ASE) is a companion app for Eye of the Beholder
echo that automaps your progress while placing monsters, items, and clue
echo book solutions directly on the map. You may also reveal the level,
echo teleport, identify any item, and edit your character.
echo.
echo Please keep in mind, if you choose to use ASE and launch the game in
echo fullscreen, you will not be able to see the ASE window.
echo.
..\..\..\util\choice /C:12 /N Please Choose:

if errorlevel = 2 goto ASE
if errorlevel = 1 goto dosbox

:dosbox
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
".\emulators\dosbox\%dosbox%" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:ASE
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
start .\util\ASE3\ASE3
".\emulators\dosbox\ece4230\dosbox.exe" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf ".\emulators\dosbox\ase.conf" -noconsole -exit -nomenu
taskkill /IM ASE3.exe
timeout 2 /nobreak
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end