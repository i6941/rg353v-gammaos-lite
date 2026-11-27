# 用途：检测另一台机器上的 OpenCode 服务是否可达、认证是否可用，不打印密码。
# 用法：
#   $env:OPENCODE_PASSWORD='...'; ./scripts/check-remote-opencode.ps1 -Url http://192.168.191.20:4096
# 说明：OpenCode HTTP 用 Basic auth，用户名固定为 opencode。
param(
    [Parameter(Mandatory = $true)][string]$Url,
    [string]$Password = $env:OPENCODE_PASSWORD
)

if (-not $Password) {
    Write-Output "NO_PASSWORD：请设置 OPENCODE_PASSWORD 环境变量或传 -Password"
    exit 2
}

$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("opencode:$Password"))
$headers = @{ Authorization = "Basic $b64" }

try {
    $info = Invoke-RestMethod -Uri "$($Url.TrimEnd('/'))/api/info" -Headers $headers -TimeoutSec 10
    Write-Output ("OK version={0} pid={1} host={2}" -f $info.version, $info.pid, $info.hostname)
    Write-Output ("urls=" + ($info.urls -join ','))
    exit 0
} catch {
    $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
    switch ($code) {
        401 { Write-Output "AUTH_FAILED 401：密码不对，或服务端没设 OPENCODE_PASSWORD" }
        0   { Write-Output ("UNREACHABLE：" + $_.Exception.Message) }
        default { Write-Output ("HTTP_" + $code + "：" + $_.Exception.Message) }
    }
    exit 1
}
