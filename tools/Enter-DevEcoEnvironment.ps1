[CmdletBinding()]
param([string]$DevEcoRoot = 'D:\DevTools\DevEcoStudio\DevEco Studio')

$ErrorActionPreference = 'Stop'
$required = @('tools\node\node.exe', 'tools\ohpm\bin\ohpm.bat', 'tools\hvigor\bin\hvigorw.bat', 'jbr\bin\java.exe', 'sdk')
foreach ($relative in $required) {
    $candidate = Join-Path $DevEcoRoot $relative
    if (-not (Test-Path -LiteralPath $candidate)) {
        throw "Missing bundled tool: $candidate. Install DevEco Studio first or pass its actual root directory."
    }
}

# Session-scoped variables only. Do not replace the user's global Node or Java.
$env:DEVECO_SDK_HOME = Join-Path $DevEcoRoot 'sdk'
$env:NODE_HOME = Join-Path $DevEcoRoot 'tools\node'
$env:JAVA_HOME = Join-Path $DevEcoRoot 'jbr'
$env:HVIGOR_USER_HOME = 'D:\HarmonyProjects\.hvigor-cache'
$env:TEMP = 'D:\DevTools\DevEcoInstallTemp'
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Path $env:HVIGOR_USER_HOME,$env:TEMP -Force | Out-Null
$env:Path = @(
    $env:NODE_HOME
    (Join-Path $DevEcoRoot 'tools\ohpm\bin')
    (Join-Path $DevEcoRoot 'tools\hvigor\bin')
    (Join-Path $env:JAVA_HOME 'bin')
    (Join-Path $DevEcoRoot 'sdk\default\openharmony\toolchains')
    $env:Path
) -join ';'
Write-Output "DevEco session environment loaded from: $DevEcoRoot"
Write-Output 'Use dot sourcing (. ./tools/Enter-DevEcoEnvironment.ps1) to retain it in this PowerShell session.'
