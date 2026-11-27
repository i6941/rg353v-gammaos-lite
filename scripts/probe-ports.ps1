param(
  [Parameter(Mandatory=$true)][string]$Target,
  [int[]]$Ports = @(22,445,4096,4097,8787,8788,45278)
)
foreach ($p in $Ports) {
  $c = New-Object System.Net.Sockets.TcpClient
  try {
    $ok = $c.ConnectAsync($Target, $p).Wait(2000)
    if ($ok -and $c.Connected) { Write-Output ("$p OPEN") } else { Write-Output ("$p closed") }
  } catch { Write-Output ("$p error") } finally { $c.Dispose() }
}
