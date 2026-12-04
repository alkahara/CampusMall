[CmdletBinding()]
param(
  [string]$BuildRoot = 'D:\HarmonyProjects\CampusMall',
  [switch]$Install
)
$ErrorActionPreference = 'Stop'
$sourceRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\CampusMall'))
$resolvedBuildRoot = [IO.Path]::GetFullPath($BuildRoot)
if ($resolvedBuildRoot -match '[^a-zA-Z0-9\-_.() @:\\/]') { throw 'BuildRoot must use an ASCII path.' }
if ($resolvedBuildRoot -eq $sourceRoot) { throw 'BuildRoot must differ from the coursework source directory.' }
$existingConfig = Join-Path $resolvedBuildRoot 'AppScope\app.json5'
if ((Test-Path -LiteralPath $existingConfig) -and -not ((Get-Content -LiteralPath $existingConfig -Raw) -match 'com.example.campusmall')) {
  throw 'The target is a different application; refusing to overwrite it.'
}
. (Join-Path $PSScriptRoot 'Enter-DevEcoEnvironment.ps1')
New-Item -ItemType Directory -Path $resolvedBuildRoot -Force | Out-Null
# Only copy owned source/config files; do not delete or synchronize caches.
$excluded = @('build','.hvigor','.idea','oh_modules','.git','local.properties')
Get-ChildItem -LiteralPath $sourceRoot -Recurse -File -Force | ForEach-Object {
  $relative = $_.FullName.Substring($sourceRoot.Length + 1)
  $segments = $relative -split '[\\/]'
  if (-not ($segments | Where-Object { $_ -in $excluded })) {
    $target = Join-Path $resolvedBuildRoot $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
    Copy-Item -LiteralPath $_.FullName -Destination $target -Force
  }
}
$sdkPath = ($env:DEVECO_SDK_HOME -replace '\\','/')
Set-Content -LiteralPath (Join-Path $resolvedBuildRoot 'local.properties') -Value ('sdk.dir=' + $sdkPath) -Encoding ASCII
$logRoot = Join-Path $PSScriptRoot '..\research\coursework'
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
Push-Location $resolvedBuildRoot
try {
  & ohpm install --all 2>&1 | Tee-Object -FilePath (Join-Path $logRoot 'ohpm-install.txt')
  if ($LASTEXITCODE -ne 0) { throw 'OHPM installation failed.' }
  & hvigorw --mode module -p product=default -p module=entry@default assembleHap --no-daemon 2>&1 |
    Tee-Object -FilePath (Join-Path $logRoot 'build.txt')
  if ($LASTEXITCODE -ne 0) { throw 'HAP compilation failed.' }
  $hap = Join-Path $resolvedBuildRoot 'entry\build\default\outputs\default\entry-default-unsigned.hap'
  $release = Join-Path $PSScriptRoot '..\交付\应用'
  New-Item -ItemType Directory -Path $release -Force | Out-Null
  Copy-Item -LiteralPath $hap -Destination (Join-Path $release 'CampusMall-api24-unsigned.hap') -Force
  if ($Install) {
    $installOutput = @(& hdc -t '127.0.0.1:5555' install -r $hap 2>&1)
    $installOutput | Tee-Object -FilePath (Join-Path $logRoot 'install.txt')
    if ($LASTEXITCODE -ne 0 -or ($installOutput -join "`n") -notmatch 'install bundle successfully') {
      throw 'HAP installation failed. Start the emulator first.'
    }
    & hdc -t '127.0.0.1:5555' shell aa force-stop com.example.campusmall | Out-Null
    $launchOutput = @(& hdc -t '127.0.0.1:5555' shell aa start -a EntryAbility -b com.example.campusmall 2>&1)
    $launchOutput | Tee-Object -FilePath (Join-Path $logRoot 'launch.txt')
    if (($launchOutput -join "`n") -notmatch 'start ability successfully') {
      throw 'Ability launch failed. Unlock the emulator screen and retry.'
    }
  }
} finally { Pop-Location }
