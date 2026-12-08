$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
  node --env-file=.env server.mjs
} finally { Pop-Location }
