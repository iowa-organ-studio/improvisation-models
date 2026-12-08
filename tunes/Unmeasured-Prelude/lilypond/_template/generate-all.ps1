# Generate every phrase listed in ..\..\phrases.json (all 15 keys, 3 layouts, 2 stages)
$phrases = Get-Content (Join-Path $PSScriptRoot "..\..\phrases.json") -Raw | ConvertFrom-Json
foreach ($p in $phrases) { & (Join-Path $PSScriptRoot "generate.ps1") $p }
