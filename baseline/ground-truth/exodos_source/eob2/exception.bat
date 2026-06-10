echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo IMPORTANT NOTE: Eye of the Beholder II was released with a bug where the numpad '9' key
echo will only move the character about half the time. The fix for this is to ensure the
echo numlock is OFF before you start the game. Please ensure it is OFF now, to avoid this
echo problem once you begin playing.
echo.
echo Press 1 to play Eye of the Beholder II: The Legend of Darkmoon using DOSBox
echo Press 2 to play Eye of the Beholder II: The Legend of Darkmoon using DOSBox with ASE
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
".\emulators\dosbox\%dosbox%" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -nomenu -exit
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
start .\util\ASE\ASE 2 "DOSBox ECE"
".\emulators\dosbox\ece4230\dosbox.exe" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf ".\emulators\dosbox\ase.conf" -noconsole -nomenu -exit
taskkill /IM ASE.exe
timeout 2 /nobreak
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:end