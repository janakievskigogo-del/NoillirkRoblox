# Copies assets/sounds into the running Studio, so playtests can play the sounds before they are uploaded
# (rbxasset://sounds/noillirk/<file>). Run it again after Studio updates, then restart Play.
$studio = Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $studio) { throw 'Open Roblox Studio first.' }
$target = Join-Path (Split-Path $studio.Path) 'content\sounds\noillirk'
if (-not (Test-Path $target)) { New-Item -ItemType Directory $target | Out-Null }
$files = Get-ChildItem (Join-Path $PSScriptRoot '..\..\assets\sounds') -Recurse -File
foreach ($file in $files) { [IO.File]::Copy($file.FullName, (Join-Path $target $file.Name), $true) }
"$($files.Count) sounds copied to $target"
