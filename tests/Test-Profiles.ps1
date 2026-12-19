#Requires -Version 5.1
# Run offline. Do not read or modify the user's installed ProxyBridge profiles.
[CmdletBinding()]
param([string]$Directory = (Join-Path (Split-Path $PSScriptRoot -Parent) 'profiles'))
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert-SameNames([string[]]$Actual, [string[]]$Expected, [string]$At) {
    if ($Actual.Count -ne $Expected.Count -or
        (Compare-Object -ReferenceObject $Expected -DifferenceObject $Actual -CaseSensitive)) {
        throw "Unexpected or missing entries: $At"
    }
}

$desktop = @('ChatGPT.exe', 'codex.exe', 'codex-code-mode-host.exe')
$expected = [ordered]@{
    'Skydive' = @('Skydive.exe')
    'Codex-ChatGPT' = $desktop
    'Codex-ChatGPT-Skydive' = $desktop + 'Skydive.exe'
}
$files = @(Get-ChildItem -LiteralPath $Directory -Filter '*.pbprofile' -File)
Assert-SameNames $files.BaseName @($expected.Keys) 'file names'

foreach ($file in $files) {
    $name = $file.BaseName
    $p = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($p.Version -cne '1.0' -or $p.Name -cne $name -or $p.CloseToTray -isnot [bool] -or
        !$p.CloseToTray -or !$p.IsTrafficLoggingEnabled -or $p.Language -cne 'zh') {
        throw "$name : wrong profile settings"
    }
    if ($p.ProxyConfigs -isnot [array] -or $p.ProxyConfigs.Count -ne 1) {
        throw "$name : expected exactly one local proxy"
    }
    $s = $p.ProxyConfigs[0]
    if ($s.Id -ne 1 -or $p.DefaultProxyConfigId -ne $s.Id -or $p.NextProxyConfigId -ne 2 -or
        $s.Type -cne 'SOCKS5' -or $s.Host -cne '127.0.0.1' -or
        $s.Port -isnot [string] -or $s.Port -cne '7897' -or
        $s.Username -cne '' -or $s.Password -cne '' -or !$s.SendDomainToProxy) {
        throw "$name : wrong proxy or credentials present"
    }
    if ($p.ProxyRules -isnot [array] -or $p.LogFilters -isnot [array]) {
        throw "$name : rules and filters must be JSON arrays"
    }
    Assert-SameNames $p.ProxyRules.ProcessName $expected[$name] "$name rules"
    Assert-SameNames $p.LogFilters.ProcessName $expected[$name] "$name filters"
    foreach ($r in $p.ProxyRules) {
        if ($r.IsEnabled -isnot [bool] -or !$r.IsEnabled -or $r.Action -cne 'PROXY' -or
            $r.ProxyConfigId -ne $s.Id -or $r.Protocol -cne 'BOTH' -or
            $r.TargetHosts -cne '*' -or $r.TargetDomains -cne '*' -or $r.TargetPorts -cne '*' -or
            $r.LocalhostViaProxy -isnot [bool] -or $r.LocalhostViaProxy) {
            throw "$name : invalid rule for $($r.ProcessName)"
        }
    }
    foreach ($f in $p.LogFilters) {
        if ($f.Mode -cne 'Include' -or $f.Ip -cne '' -or $f.Port -cne '' -or
            $f.Protocol -cne 'All' -or $f.Action -cne 'All') {
            throw "$name : filter may hide connection errors"
        }
    }
    Write-Output "OK: $name ($($p.ProxyRules.Count) rules)"
}
