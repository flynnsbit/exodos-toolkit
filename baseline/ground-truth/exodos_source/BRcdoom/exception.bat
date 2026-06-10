echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 for Buck Rogers: Countdown to Doomsday w/ Game Blaster Music and Tandy FX (no GBC)
echo Press 2 for Buck Rogers: Countdown to Doomsday w/ Adlib Music and Tandy FX (no GBC)
echo Press 3 for Buck Rogers: Countdown to Doomsday w/ Adlib Music and Tandy FX (GBC)
echo Press 4 to Quit
echo.
echo Note: Gold Box Companion (GBC) is a set of tools that includes
echo automapping, easy-to-use journal entries, combat overview, and
echo a HUD above the dosbox window. If you have selected Fullscreen
echo during install you will be unable to see the GBC tool window.
echo We have provided the choice to use GBC or not in the above options.
echo.
echo Note: Game Blaster and Dosbox Staging are not compatible with Gold Box Companion.
echo.
..\..\..\util\choice /C:1234 /N Please Choose:

if errorlevel = 4 goto end
if errorlevel = 3 goto SBGBC
if errorlevel = 2 goto SBnoGBC
if errorlevel = 1 goto GB

:SBGBC
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
IF EXIST .\util\SML.SEL .\util\ssr 0 windowresolution=960x720 windowresolution=320x240 .\emulators\dosbox\gbc.conf
IF EXIST .\util\SML.SEL .\util\ssr 0 windowresolution=2240x1680 windowresolution=320x240 .\emulators\dosbox\gbc.conf
IF EXIST .\util\MED.SEL .\util\ssr 0 windowresolution=320x240 windowresolution=960x720 .\emulators\dosbox\gbc.conf
IF EXIST .\util\MED.SEL .\util\ssr 0 windowresolution=2240x1680 windowresolution=960x720 .\emulators\dosbox\gbc.conf
IF EXIST .\util\LRG.SEL .\util\ssr 0 windowresolution=320x240 windowresolution=2240x1680 .\emulators\dosbox\gbc.conf
IF EXIST .\util\LRG.SEL .\util\ssr 0 windowresolution=960x720 windowresolution=2240x1680 .\emulators\dosbox\gbc.conf
start .\util\GBC\GBC.exe 11 "DOSBox ECE"
".\emulators\dosbox\ece4230\dosbox.exe" -conf "%var%\dosbox_GBC.conf" -conf ".\emulators\dosbox\options.conf" -conf ".\emulators\dosbox\gbc.conf" -noconsole -exit -nomenu
taskkill /IM GBC.exe
timeout 2 /nobreak
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:SBnoGBC
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
.\util\ssr 0 oplmode=cms oplmode=opl3 ".\eXoDOS\!dos\BRcdoom\dosbox.conf"
.\util\ssr 0 sbtype=gb sbtype=none ".\eXoDOS\!dos\BRcdoom\dosbox.conf"
".\emulators\dosbox\%dosbox%" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:GB
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
.\util\ssr 0 oplmode=opl3 oplmode=cms ".\eXoDOS\!dos\BRcdoom\dosbox.conf"
.\util\ssr 0 sbtype=none sbtype=gb ".\eXoDOS\!dos\BRcdoom\dosbox.conf"
".\emulators\dosbox\%dosbox%" -conf "%var%\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end