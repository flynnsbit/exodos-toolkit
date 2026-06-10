echo off
cd %VAR%
..\..\..\util\setconsole.exe /reset
echo.
echo Press 1 for System Shock (Original version)
echo Press 2 for System Shock Portable
echo.
echo SSP is an enhanced patch with several additions to the base game.
echo.
..\..\..\util\choice /C:12 /N Please Choose:

if errorlevel = 2 goto SSP
if errorlevel = 1 goto Orig

:Orig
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

:SSP
cd %VAR%
..\..\..\util\setconsole.exe /reset
cls
echo.
echo Press 1 to Launch SSP
echo Press 2 for SSP Configurator
echo.
..\..\..\util\choice /C:12 /N Please Choose:

if errorlevel = 2 goto SSPCFG
if errorlevel = 1 goto ECE

:ECE
..\..\..\util\setconsole.exe /minimize
cd ..
cd ..
cd ..
".\emulators\dosbox\%dosbox%" -conf "%var%\ssp.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:SSPCFG
cd ..
cd ..
cd ..
cd .\eXoDOS\SystemSh\SSP
SSP.EXE
goto ssp

:end