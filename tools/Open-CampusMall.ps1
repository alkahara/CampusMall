[CmdletBinding()]
param(
    [string]$DevEcoRoot = 'D:\DevTools\DevEcoStudio\DevEco Studio',
    [string]$ProjectPath = 'D:\HarmonyProjects\CampusMall',
    [string]$IDEDataRoot = 'D:\DevTools\DevEcoData'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Enter-DevEcoEnvironment.ps1') -DevEcoRoot $DevEcoRoot
if (-not (Test-Path -LiteralPath (Join-Path $ProjectPath 'build-profile.json5'))) {
    throw "Project configuration is missing: $ProjectPath"
}
New-Item -ItemType Directory -Force -Path $IDEDataRoot | Out-Null
$customProperties = Join-Path $IDEDataRoot 'idea.properties'
if (-not (Test-Path -LiteralPath $customProperties)) {
    $dataPath = $IDEDataRoot.Replace('\','/')
    @("idea.system.path=$dataPath/system", "idea.log.path=$dataPath/log") |
        Set-Content -LiteralPath $customProperties -Encoding ASCII
}
$env:DEVECOSTUDIO_PROPERTIES = $customProperties
# This is an interactive editor window that the user needs to see.
Start-Process -FilePath (Join-Path $DevEcoRoot 'bin\devecostudio64.exe') -ArgumentList ('"' + $ProjectPath + '"')
