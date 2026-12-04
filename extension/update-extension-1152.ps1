# XS Companion easy update script (ASCII only, to avoid encoding issues)
#
# Usage:
#   Double-click update-extension-1152.bat (keep it next to this file).
#   The extension folder "xs-companion" is created next to this script
#   and always replaced with the latest version.
#   First time only: in Chrome's extensions page, load the xs-companion
#   folder via "Load unpacked". After that: run this script, then press
#   the reload button on the extensions page (or restart Chrome).
#
# Behavior:
#   Reads latest.json from the publish site, downloads the zip, and only
#   replaces the xs-companion folder after a successful download and
#   extraction. On failure the current folder is left untouched.

$ErrorActionPreference = 'Stop'
$base = 'https://4423ai.github.io/xs-web/extension/'
$target = Join-Path $PSScriptRoot 'xs-companion'

try {
    $latest = Invoke-RestMethod ($base + 'latest.json')
    Write-Host "Latest version: $($latest.version)"

    $tmp = Join-Path $env:TEMP ('xs-ext-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zipPath = Join-Path $tmp 'ext.zip'
        Invoke-WebRequest ($base + $latest.zip) -OutFile $zipPath
        Expand-Archive $zipPath (Join-Path $tmp 'out')
        $src = Join-Path $tmp 'out\extension'
        if (-not (Test-Path (Join-Path $src 'manifest.json'))) {
            throw 'Downloaded file looks wrong.'
        }
        if (Test-Path $target) {
            Remove-Item $target -Recurse -Force
        }
        Move-Item $src $target
    }
    finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }

    Write-Host "Updated XS Companion to $($latest.version): $target"
    Write-Host 'Now press reload on the Chrome extensions page, or restart Chrome.'
}
catch {
    Write-Host "Update failed: $($_.Exception.Message)"
}
