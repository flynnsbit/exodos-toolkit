echo off

cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 to play Wing Commander using DOSBox
echo Press 2 to play Wing Commander using 86Box
echo.
echo No fork of DOSBox runs this game correctly. No
echo matter the cycles setting used the game is too
echo fast in some places and too slow in others. This
echo is an emulation accuracy issue.
echo.
echo We offer 86Box as an option to run this game as
echo it takes a different approach to emulation that
echo allows the game to run without issue.
echo.
..\..\..\util\choice /C:12 /N Please Choose:

if errorlevel = 2 goto 86box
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

:86box
cls
echo.
echo Some controls for 86Box:
echo.
echo Ctrl+Alt+PageUp 	= Fullscreen Mode
echo Ctrl+Alt+PageDown 	= Window Mode
echo Click Window 		= Capture Mouse
echo F8+F12 			= Release Mouse
echo.
echo In Window mode you may wish to change the size of
echo the window. To do this:
echo.
echo 1. Go to the menu bar and select 'View'
echo 2. Highlight the 'Window scale factor' line
echo 3. Select your desired multiplier
echo.
echo I recommend leaving the other settings as is
echo.
pause
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
cd eXoDOS
cd WC
cd cd
cls
"..\..\..\emulators\86Box\86Box.exe" -C ..\..\..\emulators\86Box\WC.cfg
goto end

:end