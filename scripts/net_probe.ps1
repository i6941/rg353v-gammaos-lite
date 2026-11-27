# 用途：探测关键外网路径（AI 服务 / GitHub / Google）的 DNS、TCP、TLS、HTTP 与下载速度。
# 用法：
#   ./scripts/net_probe.ps1                # 走系统代理（默认）
#   ./scripts/net_probe.ps1 -NoProxy       # 直连
#   ./scripts/net_probe.ps1 -Hosts github.com,google.com
# 说明：只探测已知主机，不做网段扫描；下载测试最多读 16 MB 就断开。
param(
    [string[]]$Hosts = @(
        'github.com', 'codeload.github.com', 'raw.githubusercontent.com', 'api.github.com',
        'google.com', 'dl.google.com', 'storage.googleapis.com', 'generativelanguage.googleapis.com',
        'api.openai.com', 'api.anthropic.com', 'chatgpt.com',
        'opencode.ai', 'models.opencode.ai'
    ),
    [switch]$NoProxy,
    [string]$ProxyUrl = 'http://127.0.0.1:7890',
    [int]$Bytes = 16MB
)

$useProxy = -not $NoProxy.IsPresent

function Test-Host($h) {
    $ips = try {
        (Resolve-DnsName $h -Type A -ErrorAction Stop | Where-Object { $_.IPAddress } | Select-Object -ExpandProperty IPAddress) -join ','
    } catch { 'DNS_FAIL' }

    $tcp = -1
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $c = [Net.Sockets.TcpClient]::new()
        $task = $c.ConnectAsync($h, 443)
        if ($task.Wait(8000)) { $tcp = $sw.ElapsedMilliseconds }
        $c.Close()
    } catch { $tcp = -1 }

    $code = 0; $ms = -1
    $sw.Restart()
    try {
        $r = Invoke-WebRequest -Uri "https://$h/" -Method Head -TimeoutSec 12 -UseBasicParsing -NoProxy:$($NoProxy.IsPresent) -Proxy $(if ($useProxy) { $ProxyUrl } else { $null }) -ErrorAction Stop
        $code = [int]$r.StatusCode
    } catch {
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode } else { $code = -1 }
    }
    $ms = $sw.ElapsedMilliseconds
    '{0,-38} dns={1,-24} tcp={2,5}ms http={3,5}ms code={4}' -f $h, $ips, $tcp, $ms, $code
}

function Test-Speed($label, $url) {
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.UseProxy = $useProxy
    if ($useProxy) { $handler.Proxy = [Net.WebProxy]::new($ProxyUrl) }
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(30)
    $req = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get, $url)
    $req.Headers.Range = [Net.Http.Headers.RangeHeaderValue]::new(0, $Bytes - 1)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $resp = $client.SendAsync($req, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).Result
        $stream = $resp.Content.ReadAsStreamAsync().Result
        $buf = New-Object byte[] 65536
        $total = 0
        while ($total -lt $Bytes) {
            $n = $stream.Read($buf, 0, $buf.Length)
            if ($n -le 0) { break }
            $total += $n
        }
        $sw.Stop()
        $mbps = [math]::Round($total / 1MB / ($sw.Elapsed.TotalSeconds), 2)
        '{0,-34} {1,6} MB in {2,5:N1}s = {3,6} MB/s (code {4})' -f $label, [math]::Round($total / 1MB, 1), $sw.Elapsed.TotalSeconds, $mbps, [int]$resp.StatusCode
        $stream.Dispose(); $resp.Dispose()
    } catch {
        '{0,-34} FAILED: {1}' -f $label, $_.Exception.Message
    } finally {
        $client.Dispose()
    }
}

"== path: " + $(if ($NoProxy.IsPresent) { 'direct' } else { 'system-proxy (127.0.0.1:7890)' }) + " =="
$Hosts | ForEach-Object { Test-Host $_ }

''
'== throughput (max 16 MB each) =='
Test-Speed 'github codeload tar.gz' 'https://codeload.github.com/TheGammaSqueeze/rk-android14/tar.gz/refs/heads/main'
Test-Speed 'dl.google.com maven jar' 'https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle/8.5.0/gradle-8.5.0.jar'
Test-Speed 'cloudflare speedtest' 'https://speed.cloudflare.com/__down?bytes=16777216'
