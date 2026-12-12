# Shrink the image before capture.
$ErrorActionPreference = 'Continue'

Write-Output '==> Cleaning component store'
Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase

Write-Output '==> Clearing temp folders'
Remove-Item -Path "$env:TEMP\*", 'C:\Windows\Temp\*' -Recurse -Force -ErrorAction SilentlyContinue

Write-Output '==> Clearing Windows Update download cache'
Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
Remove-Item 'C:\Windows\SoftwareDistribution\Download\*' -Recurse -Force -ErrorAction SilentlyContinue
Start-Service wuauserv -ErrorAction SilentlyContinue

Write-Output '==> Clearing event logs'
wevtutil el | ForEach-Object { wevtutil cl "$_" 2>$null }

Write-Output '==> Cleanup complete'
exit 0
