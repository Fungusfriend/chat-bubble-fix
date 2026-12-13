# Copyright (C) 2026 Fungusfriend
# SPDX-License-Identifier: GPL-3.0-or-later

<#
.SYNOPSIS
  Render art\preview.html with headless Microsoft Edge: the Workshop thumbnail, preview.png (512x512), or with
  -Poster the mod's poster (256x256, Contents\mods\ChatBubbleFix\common\chatbubblefix_poster.png).

.DESCRIPTION
  The page loads its font from Google Fonts, so this needs internet access. Edge runs with its own throwaway profile
  in %TEMP%, so it doesn't touch, or clash with, an Edge window that's already open. Both images come from the same
  page; a smaller -Size scales the whole page down (?size=), so it stays sharp rather than being resized afterwards.

  The game's uploader accepts only a square PNG of exactly 256x256 or 512x512, at most 1,024,000 bytes, as
  preview.png; this checks the result against that. Nothing checks the poster, but the game draws the main poster
  stretched to 200x200, so it must be square too.

.EXAMPLE
  .\art\render-preview.ps1                     # preview.png at the repo root
  .\art\render-preview.ps1 -Poster             # the poster, in the mod's common folder
  .\art\render-preview.ps1 -Out C:\temp\p.png  # somewhere else, e.g. to compare drafts
#>
param(
    [switch]$Poster,
    [ValidateSet(256, 512)]
    [int]$Size = 0,
    [string]$Out,
    [string]$Edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
)
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
if ($Size -eq 0) { $Size = if ($Poster) { 256 } else { 512 } }
if (-not $Out) {
    $Out = if ($Poster) { Join-Path $repo 'Contents\mods\ChatBubbleFix\common\chatbubblefix_poster.png' }
           else { Join-Path $repo 'preview.png' }
}

if (-not (Test-Path -LiteralPath $Edge)) { throw "Microsoft Edge not found at '$Edge'. Pass -Edge <path to msedge.exe>." }
$page = Join-Path $PSScriptRoot 'preview.html'
$url = 'file:///' + ($page -replace '\\', '/') + "?size=$Size"
$Out = [IO.Path]::GetFullPath($Out)
$profileDir = Join-Path $env:TEMP ('pz-preview-edge-' + [guid]::NewGuid().ToString('N'))

if (Test-Path -LiteralPath $Out) { Remove-Item -LiteralPath $Out }
try {
    # --virtual-time-budget gives the web font time to load before the screenshot.
    $edgeArgs = @('--headless', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
        "--window-size=$Size,$Size", '--virtual-time-budget=10000', "--user-data-dir=$profileDir",
        "--screenshot=$Out", $url)
    $p = Start-Process -FilePath $Edge -ArgumentList $edgeArgs -Wait -PassThru -WindowStyle Hidden
    if (-not (Test-Path -LiteralPath $Out)) { throw "Edge exited with code $($p.ExitCode) and wrote no screenshot." }
} finally {
    if (Test-Path -LiteralPath $profileDir) { Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction SilentlyContinue }
}

Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile($Out)
try { $w = $img.Width; $h = $img.Height } finally { $img.Dispose() }
$bytes = (Get-Item -LiteralPath $Out).Length
"{0}: {1}x{2}, {3:N0} bytes" -f $Out, $w, $h, $bytes
if ($w -ne $Size -or $h -ne $Size) { Write-Warning "Expected ${Size}x${Size}." }
if (-not $Poster -and $bytes -gt 1024000) { Write-Warning "The uploader needs preview.png to be at most 1,024,000 bytes." }
