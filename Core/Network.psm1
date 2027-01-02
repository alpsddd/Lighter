function Get-LighterPingSummary {
  param([Parameter(Mandatory=$true)][string]$Target,[int]$Count=4,[int]$TimeoutMs=1000)
  $samples = New-Object System.Collections.Generic.List[double]
  $sent = 0
  $received = 0
  for ($i=0; $i -lt $Count; $i++) {
    $sent++
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
      $reply = $ping.Send($Target,$TimeoutMs)
      if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
        $received++
        $samples.Add([double]$reply.RoundtripTime)
      }
    } catch { } finally { $ping.Dispose() }
  }
  $loss = if ($sent -gt 0) { [math]::Round((($sent-$received)/$sent)*100,1) } else { 0 }
  $average = $null
  $jitter = $null
  if ($samples.Count -gt 0) { $average = [math]::Round((($samples | Measure-Object -Average).Average),1) }
  if ($samples.Count -gt 1) {
    $differences = @()
    for ($i=1; $i -lt $samples.Count; $i++) { $differences += [math]::Abs($samples[$i]-$samples[$i-1]) }
    $jitter = [math]::Round((($differences | Measure-Object -Average).Average),1)
  }
  [pscustomobject]@{ Target=$Target; Sent=$sent; Received=$received; Lost=($sent-$received); PacketLossPercent=$loss; AverageMs=$average; JitterMs=$jitter }
}

function Get-LighterNetworkDiagnostics {
  [CmdletBinding()]
  param()
  $adapters = New-Object System.Collections.Generic.List[object]
  $gateway = $null
  try {
    foreach ($configuration in @(Get-NetIPConfiguration -ErrorAction Stop)) {
      $adapter = $configuration.NetAdapter
      if ($null -eq $adapter -or $adapter.Status -ne 'Up') { continue }
      $gateways = @($configuration.IPv4DefaultGateway | ForEach-Object { $_.NextHop })
      $dns = @()
      try { $dns = @(Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction Stop | ForEach-Object { $_.ServerAddresses } | Where-Object { $_ }) } catch { }
      if (-not $gateway -and $gateways.Count -gt 0) { $gateway = $gateways[0] }
      $adapters.Add([pscustomobject]@{
        Name=[string]$adapter.Name
        Description=[string]$adapter.InterfaceDescription
        Status=[string]$adapter.Status
        LinkSpeed=[string]$adapter.LinkSpeed
        IPv4=(@($configuration.IPv4Address | ForEach-Object { $_.IPAddress }) -join ', ')
        Gateway=($gateways -join ', ')
        DnsServers=$dns
      })
    }
  } catch { }

  $gatewayTest = $null
  if ($gateway) { $gatewayTest = Get-LighterPingSummary -Target $gateway -Count 4 -TimeoutMs 1000 }
  $internetTest = Get-LighterPingSummary -Target '1.1.1.1' -Count 4 -TimeoutMs 1200
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $dnsOk = $false
  $dnsDetail = ''
  try {
    $addresses = [System.Net.Dns]::GetHostAddresses('example.com')
    $dnsOk = ($addresses.Count -gt 0)
    $dnsDetail = if ($dnsOk) { "$($addresses.Count) adres döndürüldü|$($addresses.Count) addresses returned|Получено адресов: $($addresses.Count)" } else { 'Yanıt alınamadı|No response|Нет ответа' }
  } catch { $dnsDetail = $_.Exception.Message }
  $watch.Stop()

  [pscustomobject]@{
    ScannedAt=(Get-Date).ToString('o')
    Adapters=$adapters.ToArray()
    DefaultGateway=$gateway
    GatewayTest=$gatewayTest
    InternetTest=$internetTest
    DnsTest=[pscustomobject]@{ Host='example.com'; Success=$dnsOk; ElapsedMs=[math]::Round($watch.Elapsed.TotalMilliseconds,1); Detail=$dnsDetail }
    Note='ICMP yanıtları ağ veya hedef tarafından engellenebilir; yalnızca başarısız ping internetin tamamen kesik olduğunu kanıtlamaz.|ICMP replies may be blocked by the network or target; failed ping alone does not prove the internet is down.|Ответы ICMP могут блокироваться сетью или узлом; неудачный ping сам по себе не доказывает отсутствие интернета.'
  }
}

Export-ModuleMember -Function Get-LighterPingSummary, Get-LighterNetworkDiagnostics
