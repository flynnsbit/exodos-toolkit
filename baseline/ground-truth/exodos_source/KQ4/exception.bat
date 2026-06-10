echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 to play King's Quest IV: The Perils of Rosella using Tandy
echo Press 2 to play King's Quest IV: The Perils of Rosella using IBM PC
echo.
echo Tandy only plays the AGI version of the game, however it has enhanced sound
echo compared to the IBM AGI version, which uses PC Speaker. The IBM also contains
echo the SCI version of the game (along with SoundBlaster ^& Roland MT-32 sound) and
echo an "Ultimate" version, which is documented in the IBM menu.
echo.
..\..\..\util\choice /C:12 /N Please Choose:

if errorlevel = 2 goto dosbox
if errorlevel = 1 goto tandy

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

:tandy
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
".\emulators\dosbox\%dosbox%" -conf "%var%\tandy.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:end