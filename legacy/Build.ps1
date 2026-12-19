#Requires -Version 5.1
# Compile only. Do not launch the app, load the output, or modify any shortcuts.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$package = Get-AppxPackage -Name OpenAI.Codex | Sort-Object Version -Descending | Select-Object -First 1
if (!$package) { throw 'OpenAI.Codex is not installed for this account.' }
$icon = Join-Path $package.InstallLocation 'app\resources\icon-chatgpt.ico'
$app = Join-Path $package.InstallLocation 'app\ChatGPT.exe'
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$source = Join-Path $PSScriptRoot 'CodexProxy.cs'
$shortcut = Join-Path $PSScriptRoot 'Shortcut.cs'
foreach ($required in @($compiler, $app, $icon, $source, $shortcut)) {
    if (!(Test-Path -LiteralPath $required -PathType Leaf)) { throw "Missing: $required" }
}
$outDir = Join-Path $PSScriptRoot 'bin'
$null = New-Item -ItemType Directory -Path $outDir -Force
$output = Join-Path $outDir 'CodexProxy.exe'
& $compiler /nologo /target:winexe /platform:x64 /codepage:65001 /optimize+ /warnaserror+ /r:System.Windows.Forms.dll "/win32icon:$icon" "/out:$output" $source $shortcut
if ($LASTEXITCODE -ne 0) { throw "Build failed: $LASTEXITCODE" }

# Read the PE header as data. IMAGE_SUBSYSTEM_WINDOWS_GUI is 2.
$bytes = [IO.File]::ReadAllBytes($output)
$pe = [BitConverter]::ToInt32($bytes, 60)
if ([BitConverter]::ToUInt32($bytes, $pe) -ne 0x4550 -or
    [BitConverter]::ToUInt16($bytes, $pe + 24 + 68) -ne 2) {
    throw 'Expected a Windows GUI executable.'
}
Write-Output "Built locally (not started): $output"
