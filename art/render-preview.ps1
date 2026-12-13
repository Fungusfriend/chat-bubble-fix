# Copyright (C) 2026 Fungusfriend
# SPDX-License-Identifier: GPL-3.0-or-later

<#
.SYNOPSIS
  Render art\preview.html to the Workshop thumbnail, preview.png (512x512), with headless Microsoft Edge.

.DESCRIPTION
  The page loads its font from Google Fonts, so this needs internet access. Edge runs with its own throwaway profile
  in %TEMP%, so it doesn't touch, or clash with, an Edge window that's already open. The game's uploader accepts only a
  square PNG of exactly 256x256 or 512x512, at most 1,024,000 bytes; this checks the result against that.

.EXAMPLE
  .\art\render-preview.ps1                     # writes preview.png at the repo root
  .\art\render-preview.ps1 -Out C:\temp\p.png  # somewhere else, e.g. to compare drafts
#>
param(
    [string]$Out = (Join-Path (Split-Path $PSScriptRoot -Parent) 'preview.png'),
    [string]$Edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Edge)) { throw "Microsoft Edge not found at '$Edge'. Pass -Edge <path to msedge.exe>." }
$page = Join-Path $PSScriptRoot 'preview.html'
$url = 'file:///' + ($page -replace '\\', '/')
$Out = [IO.Path]::GetFullPath($Out)
$profileDir = Join-Path $env:TEMP ('pz-preview-edge-' + [guid]::NewGuid().ToString('N'))

if (Test-Path -LiteralPath $Out) { Remove-Item -LiteralPath $Out }
try {
    # --virtual-time-budget gives the web font time to load before the screenshot.
    $edgeArgs = @('--headless', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
        '--window-size=512,512', '--virtual-time-budget=10000', "--user-data-dir=$profileDir",
        "--screenshot=$Out", $url)
    $p = Start-Process -FilePath $Edge -ArgumentList $edgeArgs -Wait -PassThru -WindowStyle Hidden
    if (-not (Test-Path -LiteralPath $Out)) { throw "Edge exited with code $($p.ExitCode) and wrote no screenshot." }
} finally {
    if (Test-Path -LiteralPath $profileDir) { Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction SilentlyContinue }
}

Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile($Out)
try { $w = $img.Width; $h = $img.Height } finally { $img.Dispose() }
$size = (Get-Item -LiteralPath $Out).Length
"{0}: {1}x{2}, {3:N0} bytes" -f $Out, $w, $h, $size
if (-not ($w -eq $h -and ($w -eq 256 -or $w -eq 512))) { Write-Warning "The uploader needs exactly 256x256 or 512x512." }
if ($size -gt 1024000) { Write-Warning "The uploader needs at most 1,024,000 bytes." }
