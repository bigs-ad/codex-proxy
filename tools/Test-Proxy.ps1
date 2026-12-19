#Requires -Version 5.1
# Windows only. Local log inspection is opt-in; never print log lines.
[CmdletBinding()]
param(
    [ValidateRange(1, 65535)][int]$Port = 7897,
    [switch]$ProbeSocks,
    [switch]$CheckDurable
)
$ErrorActionPreference = 'Stop'

function Test-LoopbackSocks([int]$Port) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $connect = $client.ConnectAsync([System.Net.IPAddress]::Loopback, $Port)
        if (!$connect.Wait(2000)) { return 'connect timeout' }
        $client.ReceiveTimeout = 2000
        $client.SendTimeout = 2000
        $stream = $client.GetStream()
        # RFC 1928 greeting: offer no authentication. No CONNECT or target is sent.
        $stream.Write([byte[]](5, 1, 0), 0, 3)
        if ($stream.ReadByte() -ne 5) { return 'no SOCKS5 reply' }
        $method = $stream.ReadByte()
        if ($method -eq 0) { return 'OK (no authentication)' }
        if ($method -eq 255) { return 'anonymous access rejected' }
        return 'unexpected SOCKS5 method'
    } catch {
        return 'no response (check listener, protocol and port)'
    } finally {
        $client.Dispose()
    }
}

function Get-LastDurableState {
    $roots = @(
        (Join-Path $env:LOCALAPPDATA 'Codex\logs')
        (Join-Path $env:LOCALAPPDATA 'Packages\OpenAI.Codex_2p2nqsd0c76g0\LocalCache\Local\Codex\logs')
    )
    # Only accept state-change records. "previous=error" is not the new state.
    $pattern = '^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z) .{0,300}?\bapp_server_connection\.state_changed\b.{0,500}?\bhostId=durable\b.{0,900}?\b(?:next|nextState)=(connected|connecting|error|disconnected|closed|ready|reconnecting)\b'
    $last = $null
    foreach ($root in $roots) {
        if (!(Test-Path -LiteralPath $root -PathType Container)) { continue }
        $logs = Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 6
        foreach ($log in $logs) {
            $rows = Select-String -LiteralPath $log.FullName -Pattern $pattern -CaseSensitive -Encoding UTF8 -ErrorAction SilentlyContinue
            foreach ($row in $rows) {
                $fields = $row.Matches[0].Groups
                $timestamp = [DateTimeOffset]::MinValue
                if (![DateTimeOffset]::TryParse($fields[1].Value, [ref]$timestamp)) { continue }
                if (!$last -or $timestamp -gt $last.Time) {
                    $last = [pscustomobject]@{
                        Time = $timestamp
                        State = $fields[2].Value
                        Initialized = $row.Line -cmatch '\binitialized=true\b'
                    }
                }
            }
        }
    }
    if (!$last) { return 'no matching recent entry (unknown)' }
    $ready = if ($last.Initialized) { ' initialized=true' } else { '' }
    return "$($last.Time.UtcDateTime.ToString('u')) $($last.State)$ready"
}

$names = 'ChatGPT', 'codex', 'codex-code-mode-host', 'Skydive', 'ProxyBridge', 'ProxyBridgeSvc'
$processes = @(Get-Process -Name $names -ErrorAction SilentlyContinue)
$connections = @(Get-NetTCPConnection)
$listening = @($connections | Where-Object {
    $_.State -eq 'Listen' -and $_.LocalPort -eq $Port -and
    $_.LocalAddress -in @('127.0.0.1', '0.0.0.0', '::')
})
Write-Output "TCP listener on port $Port (IPv4 loopback or wildcard): $($listening.Count -gt 0)"
if ($ProbeSocks) {
    Write-Output "SOCKS5 greeting at 127.0.0.1:$Port : $(Test-LoopbackSocks $Port)"
}
if ($CheckDurable) {
    Write-Output "Last durable log event (not a live probe): $(Get-LastDurableState)"
}

# WinDivert may preserve an application's original destination. Do not label
# an external-looking port 443 socket as DIRECT or infer proxy success from it.
$rows = foreach ($name in $names) {
    $instances = @($processes | Where-Object { $_.ProcessName -eq $name })
    $tcp = @()
    if ($instances.Count -gt 0) {
        $tcp = @($connections | Where-Object { $_.OwningProcess -in $instances.Id })
    }
    $local = @($tcp | Where-Object {
        $_.State -eq 'Established' -and $_.RemotePort -eq $Port -and
        $_.RemoteAddress -in @('127.0.0.1', '::1', '::ffff:127.0.0.1')
    })
    [pscustomobject]@{
        Process = $name
        Running = $instances.Count
        ToLocalPort = $local.Count
        Established443 = @($tcp | Where-Object { $_.RemotePort -eq 443 -and $_.State -eq 'Established' }).Count
        SynSent443 = @($tcp | Where-Object { $_.RemotePort -eq 443 -and $_.State -eq 'SynSent' }).Count
    }
}
$rows | Format-Table -AutoSize
Write-Output 'TCP snapshot only. Check ProxyBridge Live Connections AND the upstream proxy log for routing.'
