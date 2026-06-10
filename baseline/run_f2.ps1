# F2 launcher wrapper for ExoDOSConverter regression baseline (Phase F2).
#
# Runs the pre-Phase-D converter against baseline\packlists\Top300Games.lst
# in TDL mode. All output streams captured to a timestamped log file under
# D:\ExoDosBuilds\logs\.
#
# Designed for detached/background invocation:
#   powershell -ExecutionPolicy Bypass -File baseline\run_f2.ps1
#
# Override defaults via env vars:
#   $env:F2_PACKLIST  - default: baseline\packlists\Top300Games.lst
#   $env:F2_LAUNCHER  - default: tdl
#   $env:F2_OUT       - default: D:\ExoDosBuilds
#   $env:F2_NAME      - default: <packlist-stem>-<launcher>

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $repoRoot

$packlist = if ($env:F2_PACKLIST) { $env:F2_PACKLIST } else { 'baseline\packlists\Top300Games.lst' }
$launcher = if ($env:F2_LAUNCHER) { $env:F2_LAUNCHER } else { 'tdl' }
$outRoot  = if ($env:F2_OUT)      { $env:F2_OUT }      else { 'D:\ExoDosBuilds' }

$logDir = Join-Path $outRoot 'logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

$ts  = Get-Date -Format 'yyyyMMdd-HHmmss'
$packStem = [System.IO.Path]::GetFileNameWithoutExtension($packlist)
$buildName = if ($env:F2_NAME) { $env:F2_NAME } else { "$packStem-$launcher" }
$log = Join-Path $logDir "F2-$buildName-$ts.log"

"F2 wrapper start: $(Get-Date -Format 'o')"          | Out-File -FilePath $log -Encoding utf8
"  repoRoot:  $repoRoot"                              | Out-File -FilePath $log -Append -Encoding utf8
"  packlist:  $packlist"                              | Out-File -FilePath $log -Append -Encoding utf8
"  launcher:  $launcher"                              | Out-File -FilePath $log -Append -Encoding utf8
"  outRoot:   $outRoot"                               | Out-File -FilePath $log -Append -Encoding utf8
"  buildName: $buildName"                             | Out-File -FilePath $log -Append -Encoding utf8
"  pythonExe: $(Get-Command python | Select-Object -ExpandProperty Source)" | Out-File -FilePath $log -Append -Encoding utf8
"----runner output----"                               | Out-File -FilePath $log -Append -Encoding utf8

# Run python with -u (unbuffered stdout/stderr) so output appears in the log
# as it happens, not just on exit. All streams merged into the log via *>>.
# Note: $LASTEXITCODE is set after python exits.
python -u baseline\runner.py --packlist $packlist --launcher $launcher --out $outRoot --name $buildName *>> $log
$rc = $LASTEXITCODE

"----runner exit: $rc at $(Get-Date -Format 'o')----" | Out-File -FilePath $log -Append -Encoding utf8

exit $rc
