#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('task_run', 'task_restart', 'task_wait')]
    [string]$Tool,
    [Parameter(Mandatory)][string]$ArgumentsJson
)

$ErrorActionPreference = 'Stop'
$arguments = ConvertFrom-Json -InputObject $ArgumentsJson -AsHashtable -NoEnumerate
if ($arguments -isnot [System.Collections.IDictionary] -or
    $arguments.cfg -isnot [string] -or [string]::IsNullOrWhiteSpace($arguments.cfg)) {
    throw '请传入含明确 cfg 的 JSON 对象。'
}

[uri]$endpoint = $env:MOONCANCER_MCP_URL ?? 'http://127.0.0.1:18765/mcp'
if (!$endpoint.IsAbsoluteUri -or $endpoint.Scheme -notin 'http','https' -or
    $endpoint.PathAndQuery -cne '/mcp' -or $endpoint.UserInfo -or $endpoint.Fragment) {
    throw '请检查 MOONCANCER_MCP_URL，应为 MoonCancer 设置中复制的 /mcp 地址。'
}
if (!$endpoint.IsLoopback -and !$env:MOONCANCER_MCP_TOKEN) {
    throw '局域网模式需要 MOONCANCER_MCP_TOKEN。'
}

# MoonCancer 使用无状态 Streamable HTTP，每次 POST 对应一条 JSON-RPC 请求。
function Send-MoonCancerRequest([hashtable]$Message) {
    $Message.jsonrpc = '2.0'
    $json = ConvertTo-Json -InputObject $Message -Depth 64 -Compress
    $body = [Net.Http.StringContent]::new($json, [Text.Encoding]::UTF8, 'application/json')
    $response = $null
    try {
        $response = $client.PostAsync($endpoint, $body).GetAwaiter().GetResult()
        $null = $response.EnsureSuccessStatusCode()
        if (!$Message.ContainsKey('id')) { return }
        $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        # SSE 中可夹有心跳和通知，只取匹配当前请求的响应。
        $frames = if ($response.Content.Headers.ContentType.MediaType -eq 'text/event-stream') {
            [regex]::Matches($text, '(?m)^data: *(.+)$') | ForEach-Object { $_.Groups[1].Value }
        } else { $text }
        foreach ($frame in $frames) {
            $reply = ConvertFrom-Json -InputObject $frame
            if ($reply.id -ne $Message.id) { continue }
            if ($reply.error) { throw ($reply.error | ConvertTo-Json -Depth 64 -Compress) }
            if ($null -ne $reply.result) { return $reply.result }
        }
        throw 'MCP 响应不完整。先查 status，勿重复启动。'
    } finally {
        if ($response) { $response.Dispose() }
        $body.Dispose()
    }
}

$handler = [Net.Http.SocketsHttpHandler]::new()
$handler.ConnectTimeout = [TimeSpan]::FromSeconds(15)
$handler.AllowAutoRedirect = $false
$handler.UseProxy = $false
$client = [Net.Http.HttpClient]::new($handler)
try {
    $client.Timeout = [Threading.Timeout]::InfiniteTimeSpan
    $client.DefaultRequestHeaders.Accept.ParseAdd('application/json, text/event-stream')
    if ($env:MOONCANCER_MCP_TOKEN) {
        if (!$env:MOONCANCER_MCP_URL) { throw '使用令牌时须同时指定 MOONCANCER_MCP_URL。' }
        $client.DefaultRequestHeaders.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $env:MOONCANCER_MCP_TOKEN)
    }
    $init = Send-MoonCancerRequest @{id=1; method='initialize'; params=@{
        protocolVersion='2025-06-18'; capabilities=@{}; clientInfo=@{name='mooncancer-skill'; version='1.0'}
    }}
    if ($init.serverInfo.name -cne 'MoonCancer') { throw '服务名称不是 MoonCancer，取消提交。' }
    $client.DefaultRequestHeaders.Add('MCP-Protocol-Version', [string]$init.protocolVersion)
    Send-MoonCancerRequest @{method='notifications/initialized'}
    $result = Send-MoonCancerRequest @{id=2; method='tools/call'; params=@{name=$Tool; arguments=$arguments}}
    $outputData = $result.structuredContent ?? $result.content
    if ($null -eq $outputData) { throw 'MCP 未返回任务结果，先查 status。' }
    ConvertTo-Json -InputObject $outputData -Depth 64 -Compress
    if ($result.isError) { exit 1 }
} finally {
    $client.Dispose()
}
