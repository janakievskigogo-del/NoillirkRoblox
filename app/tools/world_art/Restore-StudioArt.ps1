# Run with Studio open after an update. Only add missing Noillirk scenery files.
$ErrorActionPreference = 'Stop'
$locations = @(Get-Process -Name RobloxStudioBeta | Select-Object -ExpandProperty Path -Unique)
if ($locations.Count -ne 1) { throw 'Open a single Studio version before restoring scenery.' }
$textures = Join-Path (Split-Path -Parent $locations[0]) 'content\textures'
if (!(Test-Path -LiteralPath $textures -PathType Container)) { throw "Missing $textures" }
$destination = Join-Path $textures 'noillirk'
if (!(Test-Path -LiteralPath $destination)) {
    New-Item -ItemType Directory -Path $destination | Out-Null
}
if ((Get-Item -LiteralPath $destination).LinkType) { throw 'Unexpected link in texture path.' }
$source = Join-Path $PSScriptRoot '..\..\assets\world'
$manifest = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\..\src\client\World\SceneArt.luau')
foreach ($i in 1..8) {
    $file = Join-Path $source "atlas$i.png"
    $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    $names = @("atlas$i.png")
    $version = "atlas$i-" + $hash.Substring(0, 10).ToLowerInvariant() + '.png'
    if ($manifest.Contains($version)) { $names += $version }
    foreach ($name in $names) {
        $target = Join-Path $destination $name
        if (!(Test-Path -LiteralPath $target)) { [IO.File]::Copy($file, $target, $false) }
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $hash) {
            throw "Different artwork already exists at $target. Left intact."
        }
        Write-Output "Verified $name"
    }
}
