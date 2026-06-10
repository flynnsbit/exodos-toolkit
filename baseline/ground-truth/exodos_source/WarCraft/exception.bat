echo off
cls

:dosbox
.\eXoDOS\WarCraft\WarcraftMouseHelper.exe ".\emulators\dosbox\%dosbox%" -conf ".\eXoDOS\!dos\WarCraft\dosbox.conf" -conf ".\emulators\dosbox\options.conf" -conf %conf% -noconsole -exit -nomenu
del stdout.txt
del stderr.txt
if exist glide.* del glide.*
if exist .\eXoDOS\CWSDPMI.swp del .\eXoDOS\CWSDPMI.swp
goto end

:end