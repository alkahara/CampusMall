[CmdletBinding()]
param([string]$DevEcoRoot = 'D:\DevTools\DevEcoStudio\DevEco Studio')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Enter-DevEcoEnvironment.ps1') -DevEcoRoot $DevEcoRoot
$emulator = Join-Path $DevEcoRoot 'tools\emulator\Emulator.exe'
if (-not (Test-Path -LiteralPath $emulator)) { throw 'DevEco emulator not found.' }
# The emulator is intentionally visible for interactive app demonstration.
Start-Process -FilePath $emulator -ArgumentList '-start CampusMall_Pura90 -instancePath D:\HarmonyProjects\Emulator -imageRoot D:\HarmonyProjects\SystemImages'
