echo off
.\util\setconsole.exe /reset
if NOT exist ".\eXoDOS\wastland\*.SEL" goto pick
echo.
echo The last time you played, you selected
for /R ".\eXoDOS\wastland\" %%f in (*.SEL) do (
  echo %%~nf
)
echo.
echo Would you like to continue in this mode?
rem echo.
rem echo Note: If you would like to run setup, press N
rem echo.
.\util\choice /C:YN /N [Y]es or [N]o

If errorlevel = 2 goto :pick
If errorlevel = 1 goto :machine

:machine
for /R ".\eXoDOS\wastland\" %%f in (*.SEL) do (
  set MACHINE=%%~nf
)
if exist ".\eXoDOS\wastland\COMP.SEL" set MACHINE=CGA
goto dosbox

:pick
cls
echo.
echo Press 1 to play Wasteland in CGA
echo Press 2 to play Wasteland in CGA Composite
echo Press 3 to play Wasteland in EGA
echo Press 4 to play Wasteland in Tandy Mode
rem echo Press 5 to run the Setup Tool
echo.
rem echo The Reset Tool will reset maps, so that you cna play them again. It does not
rem echo reset your characters though. This way, you may use characters you have already
rem echo built up to replay old maps. This tool was created for the CD release of the game.
rem echo.
.\util\choice /C:1234 /N Please Choose:

rem if errorlevel = 5 goto setup
if errorlevel = 4 goto TANDY
if errorlevel = 3 goto EGA
if errorlevel = 2 goto CGAComp
if errorlevel = 1 goto CGA

:setup
echo > ".\eXoDOS\wastland\setup.SEL"
set MACHINE=EGA
goto dosbox

:CGA
del ".\eXoDOS\wastland\*.SEL"
echo > ".\eXoDOS\wastland\CGA.SEL"
set MACHINE=CGA
goto dosbox

:CGAComp
del ".\eXoDOS\wastland\*.SEL"
echo > ".\eXoDOS\wastland\COMP.SEL"
set MACHINE=CGA
goto dosbox

:EGA
del ".\eXoDOS\wastland\*.SEL"
echo > ".\eXoDOS\wastland\EGA.SEL"
set MACHINE=EGA
goto dosbox

:TANDY
del ".\eXoDOS\wastland\*.SEL"
echo > ".\eXoDOS\wastland\TANDY.SEL"
set MACHINE=TANDY
goto dosbox

:dosbox
.\util\setconsole.exe /minimize
".\emulators\dosbox\%dosbox%" -conf ".\eXoDOS\!dos\wastland\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -machine %MACHINE%
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:end