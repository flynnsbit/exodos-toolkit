echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 to play Ultima V - Warriors of Destiny
echo Press 2 to play Ultima V - Warriors of Destiny with Ultimapper5
echo Press 3 to play Ultima V - Warriors of Destiny (Upgrade)
echo Press 4 to play Ultima V - Warriors of Destiny (Upgrade) with Ultimapper5
echo.
echo Ultimapper5 is a companion app for Ultima V that automaps your
echo progress while displaying a HUD that shows your HP, MP, status,
echo experience, class, level, attributes, and equipment. It also has
echo optional spell list, inventory list, auto level up, and auto-
echo combat. If you have selected Fullscreen during install you will
echo be unable to see the Ultimapper 5 tool window.
echo.
echo Note: Dosbox Staging is not compatible with Ultimapper5.
echo.
echo The upgraded version of the game adds:
echo  * Original Music Score (Apple II / Commodore 128)
echo  * Music during Intro and Finale
echo  * Amiga music during Character Creation
echo.
..\..\..\util\choice /C:1234 /N Please Choose:

if errorlevel = 4 goto UM5u
if errorlevel = 3 goto dosboxu
if errorlevel = 2 goto UM5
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

:dosboxu
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
".\emulators\dosbox\%dosbox%" -conf "%var%\dosbox_upg.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:UM5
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
start .\util\Ultimapper5\Ultimapper_5 1 "DOSBox ECE"
".\emulators\dosbox\ece4230\dosbox.exe" -conf "%var%\dosbox_GBC.conf" -conf ".\emulators\dosbox\options.conf" -conf ".\emulators\dosbox\gbc.conf" -noconsole -exit -nomenu
taskkill /IM Ultimapper_5.exe
timeout 2 /nobreak
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:UM5u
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
start .\util\Ultimapper5\Ultimapper_5 2 "DOSBox ECE"
".\emulators\dosbox\ece4230\dosbox.exe" -conf "%var%\dosbox_upg_GBC.conf" -conf ".\emulators\dosbox\options.conf" -conf ".\emulators\dosbox\gbc.conf" -noconsole -exit -nomenu
taskkill /IM Ultimapper_5.exe
timeout 2 /nobreak
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end