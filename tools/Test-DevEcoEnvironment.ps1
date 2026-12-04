[CmdletBinding()]
param(
    [string]$DevEcoRoot = 'D:\DevTools\DevEcoStudio\DevEco Studio',
    [string]$ProjectPath = 'D:\HarmonyProjects\CampusMall',
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Stop'
$toolPaths = [ordered]@{
    Node = 'tools\node\node.exe'
    OHPM = 'tools\ohpm\bin\ohpm.bat'
    Hvigor = 'tools\hvigor\bin\hvigorw.bat'
    Java = 'jbr\bin\java.exe'
    SDK = 'sdk'
}
$checks = foreach ($name in $toolPaths.Keys) {
    $candidate = Join-Path $DevEcoRoot $toolPaths[$name]
    [pscustomobject]@{ Tool = $name; Path = $candidate; Exists = (Test-Path -LiteralPath $candidate) }
}
$productInfo = Join-Path $DevEcoRoot 'product-info.json'
$productVersion = $null
$buildNumber = $null
if (Test-Path -LiteralPath $productInfo) {
    $product = Get-Content -LiteralPath $productInfo -Raw | ConvertFrom-Json
    $productVersion = $product.version
    $buildNumber = $product.buildNumber
}
$volumes = foreach ($driveName in @('C', 'D')) {
    $drive = Get-PSDrive -Name $driveName -ErrorAction SilentlyContinue
    if ($drive) {
        [pscustomobject]@{ Drive = $driveName; FreeGiB = [math]::Round($drive.Free / 1GB, 2) }
    }
}
$report = [ordered]@{
    CheckedAt = [DateTimeOffset]::Now.ToString('o')
    DevEcoRoot = $DevEcoRoot
    IDEPresent = (Test-Path -LiteralPath (Join-Path $DevEcoRoot 'bin\devecostudio64.exe'))
    ProductVersion = $productVersion
    BuildNumber = $buildNumber
    ToolChecks = @($checks)
    ProjectPath = $ProjectPath
    ProjectPresent = (Test-Path -LiteralPath (Join-Path $ProjectPath 'build-profile.json5'))
    FreeSpace = @($volumes)
    ValidationScope = 'file_presence_only'
    Note = 'This script checks files only. Actual build and device verification is recorded separately in research/environment-verification.json.'
}
$json = $report | ConvertTo-Json -Depth 6
if ($ReportPath) {
    $json | Set-Content -LiteralPath $ReportPath -Encoding UTF8
}
$json
