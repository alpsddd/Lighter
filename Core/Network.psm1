function Get-LighterPingSummary {
  param([Parameter(Mandatory=$true)][string]$Target,[int]$Count=5,[int]$TimeoutMs=1200)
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
  $average = $null; $jitter = $null; $minimum = $null; $maximum = $null
  if ($samples.Count -gt 0) {
    $average = [math]::Round((($samples | Measure-Object -Average).Average),1)
    $minimum = [math]::Round((($samples | Measure-Object -Minimum).Minimum),1)
    $maximum = [math]::Round((($samples | Measure-Object -Maximum).Maximum),1)
  }
  if ($samples.Count -gt 1) {
    $differences = New-Object System.Collections.Generic.List[double]
    for ($i=1; $i -lt $samples.Count; $i++) { $differences.Add([math]::Abs($samples[$i]-$samples[$i-1])) }
    $jitter = [math]::Round((($differences | Measure-Object -Average).Average),1)
  }
  [pscustomobject]@{
    Target=$Target; Sent=$sent; Received=$received; Lost=($sent-$received)
    PacketLossPercent=$loss; MinimumMs=$minimum; MaximumMs=$maximum
    AverageMs=$average; JitterMs=$jitter
  }
}

function Test-LighterTcpConnection {
  param([Parameter(Mandatory=$true)][string]$Target,[int]$Port=443,[int]$TimeoutMs=2500)
  $client = New-Object System.Net.Sockets.TcpClient
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $success = $false; $detail = ''
  try {
    $async = $client.BeginConnect($Target,$Port,$null,$null)
    $connected = $async.AsyncWaitHandle.WaitOne($TimeoutMs,$false)
    if ($connected -and $client.Connected) {
      $client.EndConnect($async)
      $success = $true
      $detail = 'TCP bağlantısı kuruldu.|TCP connection established.|TCP-соединение установлено.'
    } else {
      $detail = 'Bağlantı zaman aşımına uğradı.|Connection timed out.|Время ожидания соединения истекло.'
    }
  } catch {
    $detail = $_.Exception.Message
  } finally {
    $watch.Stop()
    $client.Close()
  }
  [pscustomobject]@{
    Target=$Target; Port=$Port; Success=$success
    ElapsedMs=[math]::Round($watch.Elapsed.TotalMilliseconds,1)
    Detail=$detail
  }
}

function Test-LighterDnsLookup {
  param([Parameter(Mandatory=$true)][string]$HostName,[string]$Server='')
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $success = $false; $count = 0; $detail = ''
  try {
    if (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue) {
      $args = @{ Name=$HostName; DnsOnly=$true; ErrorAction='Stop' }
      if ($Server) { $args.Server=$Server }
      $records = @(Resolve-DnsName @args | Where-Object { $_.IPAddress -or $_.NameHost -or $_.Type -eq 'A' -or $_.Type -eq 'AAAA' })
      $count = $records.Count
    } else {
      $records = [System.Net.Dns]::GetHostAddresses($HostName)
      $count = $records.Count
    }
    $success = $count -gt 0
    $detail = if ($success) { "$count adres kaydı döndü.|$count address records returned.|Получено записей адресов: $count." } else { 'DNS yanıtı yok.|No DNS records returned.|DNS-записи не получены.' }
  } catch {
    $detail = $_.Exception.Message
  }
  $watch.Stop()
  [pscustomobject]@{
    Host=$HostName; Server=$Server; Success=$success; RecordCount=$count
    ElapsedMs=[math]::Round($watch.Elapsed.TotalMilliseconds,1); Detail=$detail
  }
}

function Test-LighterHttpsEndpoint {
  param([Parameter(Mandatory=$true)][string]$Url,[int]$TimeoutMs=4500)
  $watch = [System.Diagnostics.Stopwatch]::StartNew()
  $success = $false; $status = ''; $detail = ''
  $response = $null
  try {
    $request = [System.Net.HttpWebRequest]::Create($Url)
    $request.Method = 'HEAD'
    $request.Timeout = $TimeoutMs
    $request.ReadWriteTimeout = $TimeoutMs
    $request.AllowAutoRedirect = $true
    $request.UserAgent = 'Lighter-Network-Check'
    $response = $request.GetResponse()
    $status = [string][int]$response.StatusCode
    $success = $true
    $detail = 'HTTPS yanıtı alındı.|HTTPS response received.|Получен ответ HTTPS.'
  } catch [System.Net.WebException] {
    if ($_.Exception.Response) {
      $response = $_.Exception.Response
      try { $status = [string][int]$response.StatusCode } catch { }
      $success = $true
      $detail = 'Sunucu HTTP yanıtı verdi; bağlantı kurulabildi.|The server returned an HTTP response; connection succeeded.|Сервер ответил по HTTP; соединение установлено.'
    } else {
      $detail = $_.Exception.Message
    }
  } catch {
    $detail = $_.Exception.Message
  } finally {
    if ($response) { $response.Close() }
    $watch.Stop()
  }
  [pscustomobject]@{
    Url=$Url; Success=$success; StatusCode=$status
    ElapsedMs=[math]::Round($watch.Elapsed.TotalMilliseconds,1); Detail=$detail
  }
}

function Get-LighterNetworkDiagnostics {
  [CmdletBinding()]
  param()

  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  } catch { }

  $adapters = New-Object System.Collections.Generic.List[object]
  $profiles = @()
  try {
    $profiles = @(Get-NetConnectionProfile -ErrorAction Stop | ForEach-Object {
      [pscustomobject]@{
        Name=[string]$_.Name
        InterfaceAlias=[string]$_.InterfaceAlias
        NetworkCategory=[string]$_.NetworkCategory
        IPv4Connectivity=[string]$_.IPv4Connectivity
        IPv6Connectivity=[string]$_.IPv6Connectivity
      }
    })
  } catch { }

  $configs = @()
  try { $configs = @(Get-NetIPConfiguration -ErrorAction Stop) } catch { }
  foreach ($configuration in $configs) {
    $adapter = $configuration.NetAdapter
    if ($null -eq $adapter) { continue }
    $index = [int]$adapter.ifIndex
    $ipv4 = @($configuration.IPv4Address | ForEach-Object { $_.IPAddress } | Where-Object { $_ })
    $ipv6 = @()
    $dns = @()
    $gateways = @()
    $dhcp4 = ''; $dhcp6 = ''; $suffix = ''
    try { $ipv6 = @(Get-NetIPAddress -InterfaceIndex $index -AddressFamily IPv6 -ErrorAction Stop | Where-Object { $_.IPAddress -notlike 'fe80::*' } | ForEach-Object { $_.IPAddress }) } catch { }
    try { $dns = @(Get-DnsClientServerAddress -InterfaceIndex $index -ErrorAction Stop | ForEach-Object { $_.ServerAddresses } | Where-Object { $_ } | Select-Object -Unique) } catch { }
    try { $gateways += @($configuration.IPv4DefaultGateway | ForEach-Object { $_.NextHop }) } catch { }
    try { $gateways += @($configuration.IPv6DefaultGateway | ForEach-Object { $_.NextHop }) } catch { }
    try {
      $ip4 = Get-NetIPInterface -InterfaceIndex $index -AddressFamily IPv4 -ErrorAction Stop | Select-Object -First 1
      if ($ip4) { $dhcp4=[string]$ip4.Dhcp }
    } catch { }
    try {
      $ip6 = Get-NetIPInterface -InterfaceIndex $index -AddressFamily IPv6 -ErrorAction Stop | Select-Object -First 1
      if ($ip6) { $dhcp6=[string]$ip6.Dhcp }
    } catch { }
    try { $suffix=[string]$configuration.DNSSuffix } catch { }

    $statistics = $null
    try { $statistics = Get-NetAdapterStatistics -Name $adapter.Name -ErrorAction Stop } catch { }
    $adapters.Add([pscustomobject]@{
      Name=[string]$adapter.Name
      Description=[string]$adapter.InterfaceDescription
      Status=[string]$adapter.Status
      LinkSpeed=[string]$adapter.LinkSpeed
      InterfaceIndex=$index
      MacAddress=[string]$adapter.MacAddress
      MediaType=[string]$adapter.MediaType
      IPv4=($ipv4 -join ', ')
      IPv6=($ipv6 -join ', ')
      Gateway=(@($gateways | Where-Object { $_ } | Select-Object -Unique) -join ', ')
      DnsServers=$dns
      DnsSuffix=$suffix
      DhcpIPv4=$dhcp4
      DhcpIPv6=$dhcp6
      ReceivedBytes=if ($statistics) { [long]$statistics.ReceivedBytes } else { $null }
      SentBytes=if ($statistics) { [long]$statistics.SentBytes } else { $null }
      ReceivedErrors=if ($statistics) { [long]$statistics.ReceivedPacketErrors } else { $null }
      SentErrors=if ($statistics) { [long]$statistics.OutboundPacketErrors } else { $null }
      ReceivedDiscarded=if ($statistics) { [long]$statistics.ReceivedDiscardedPackets } else { $null }
      SentDiscarded=if ($statistics) { [long]$statistics.OutboundDiscardedPackets } else { $null }
    })
  }

  $routes = @()
  try {
    $routes = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 6 | ForEach-Object {
      [pscustomobject]@{ Family='IPv4'; InterfaceAlias=[string]$_.InterfaceAlias; NextHop=[string]$_.NextHop; RouteMetric=[int]$_.RouteMetric }
    })
  } catch { }
  try {
    $routes += @(Get-NetRoute -DestinationPrefix '::/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 6 | ForEach-Object {
      [pscustomobject]@{ Family='IPv6'; InterfaceAlias=[string]$_.InterfaceAlias; NextHop=[string]$_.NextHop; RouteMetric=[int]$_.RouteMetric }
    })
  } catch { }

  $defaultGateway = $null
  $firstRoute = $routes | Where-Object { $_.Family -eq 'IPv4' } | Select-Object -First 1
  if ($firstRoute -and $firstRoute.NextHop -and $firstRoute.NextHop -ne '0.0.0.0') { $defaultGateway = $firstRoute.NextHop }
  if (-not $defaultGateway) {
    $firstAdapter = $adapters | Where-Object { $_.Gateway } | Select-Object -First 1
    if ($firstAdapter) { $defaultGateway = ($firstAdapter.Gateway -split ',')[0].Trim() }
  }

  $gatewayTest = $null
  if ($defaultGateway) { $gatewayTest = Get-LighterPingSummary -Target $defaultGateway -Count 5 -TimeoutMs 1000 }
  $pingTargets = @(
    @{ Name='Cloudflare DNS'; Address='1.1.1.1' },
    @{ Name='Google DNS'; Address='8.8.8.8' }
  )
  $connectivity = New-Object System.Collections.Generic.List[object]
  foreach ($target in $pingTargets) {
    $ping = Get-LighterPingSummary -Target $target.Address -Count 5 -TimeoutMs 1100
    $tcp = Test-LighterTcpConnection -Target $target.Address -Port 443 -TimeoutMs 2200
    $connectivity.Add([pscustomobject]@{
      Name=$target.Name; Address=$target.Address; Ping=$ping; Tcp443=$tcp
    })
  }

  $dnsTests = New-Object System.Collections.Generic.List[object]
  foreach ($hostName in @('example.com','microsoft.com','cloudflare.com')) {
    $dnsTests.Add((Test-LighterDnsLookup -HostName $hostName))
  }
  $dnsServers = @($adapters | ForEach-Object { $_.DnsServers } | Where-Object { $_ } | Select-Object -Unique | Select-Object -First 4)
  $dnsServerTests = New-Object System.Collections.Generic.List[object]
  foreach ($server in $dnsServers) {
    $dnsServerTests.Add((Test-LighterDnsLookup -HostName 'example.com' -Server $server))
  }

  $httpsTest = Test-LighterHttpsEndpoint -Url 'https://www.msftconnecttest.com/connecttest.txt'

  $proxy = [pscustomobject]@{ WinHttp=''; UserProxyEnabled=$false; UserProxyServer=''; AutoConfigUrl='' }
  try {
    $proxy.WinHttp = (& netsh.exe winhttp show proxy 2>&1 | Out-String).Trim()
  } catch { }
  try {
    $settings = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
    $proxy.UserProxyEnabled = [bool]$settings.ProxyEnable
    $proxy.UserProxyServer = [string]$settings.ProxyServer
    $proxy.AutoConfigUrl = [string]$settings.AutoConfigURL
  } catch { }

  $firewallProfiles = @()
  try {
    $firewallProfiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop | ForEach-Object {
      [pscustomobject]@{ Name=[string]$_.Name; Enabled=[bool]$_.Enabled; DefaultInboundAction=[string]$_.DefaultInboundAction; DefaultOutboundAction=[string]$_.DefaultOutboundAction }
    })
  } catch { }

  $wifiRaw = ''
  try { $wifiRaw = (& netsh.exe wlan show interfaces 2>&1 | Out-String).Trim() } catch { }
  $wifiSummary = ''
  if ($wifiRaw) {
    $ssidMatch = [regex]::Match($wifiRaw,'(?im)^\s*SSID\s*:\s*(.+)$')
    $signalMatch = [regex]::Match($wifiRaw,'(?im)^\s*Signal\s*:\s*(.+)$')
    $channelMatch = [regex]::Match($wifiRaw,'(?im)^\s*Channel\s*:\s*(.+)$')
    $radioMatch = [regex]::Match($wifiRaw,'(?im)^\s*Radio type\s*:\s*(.+)$')
    $wifiParts = @()
    if ($ssidMatch.Success) { $wifiParts += 'SSID: '+$ssidMatch.Groups[1].Value.Trim() }
    if ($signalMatch.Success) { $wifiParts += 'Signal: '+$signalMatch.Groups[1].Value.Trim() }
    if ($channelMatch.Success) { $wifiParts += 'Channel: '+$channelMatch.Groups[1].Value.Trim() }
    if ($radioMatch.Success) { $wifiParts += 'Radio: '+$radioMatch.Groups[1].Value.Trim() }
    $wifiSummary = $wifiParts -join ' · '
  }

  [pscustomobject]@{
    ScannedAt=(Get-Date).ToString('o')
    Adapters=$adapters.ToArray()
    Profiles=$profiles
    DefaultGateway=$defaultGateway
    DefaultRoutes=$routes
    GatewayTest=$gatewayTest
    ConnectivityTests=$connectivity.ToArray()
    DnsTests=$dnsTests.ToArray()
    DnsServerTests=$dnsServerTests.ToArray()
    HttpsTest=$httpsTest
    FirewallProfiles=$firewallProfiles
    Proxy=$proxy
    WifiSummary=$wifiSummary
    WifiRaw=$wifiRaw
    Note='Ping ve bağlantı testleri yalnızca anlık örneklerdir. ICMP engellenebilir; başarısız ping tek başına internet kesintisi anlamına gelmez. Arayüz sayaçları oturum başlangıcından itibaren biriken değerlerdir; hız testi değildir.|Ping and connection checks are point-in-time samples. ICMP may be blocked; failed ping alone does not mean the internet is down. Adapter counters are session totals, not a speed test.|Проверки ping и соединения — моментальные измерения. ICMP может блокироваться; сбой ping сам по себе не означает отсутствие интернета. Счётчики адаптера накопительные, это не тест скорости.'
  }
}

Export-ModuleMember -Function Get-LighterPingSummary, Test-LighterTcpConnection, Test-LighterDnsLookup, Get-LighterNetworkDiagnostics
