function Get-LighterDiskHealth {
  [CmdletBinding()]
  param()
  try { $disks = @(Get-PhysicalDisk -ErrorAction Stop) } catch { return @() }
  $results = foreach ($disk in $disks) {
    $counter = $null
    try { $counter = Get-StorageReliabilityCounter -PhysicalDisk $disk -ErrorAction Stop } catch {
      try { $counter = $disk | Get-StorageReliabilityCounter -ErrorAction Stop } catch { }
    }
    $values = @{}
    foreach ($name in @('Temperature','Wear','PowerOnHours','ReadErrorsTotal','WriteErrorsTotal','ReadErrorsUncorrected','WriteErrorsUncorrected')) {
      $value = $null
      if ($counter -and $counter.PSObject.Properties[$name]) {
        $candidate = $counter.PSObject.Properties[$name].Value
        if ($null -ne $candidate) { try { if ([double]$candidate -ge 0) { $value = $candidate } } catch { } }
      }
      $values[$name] = $value
    }
    [pscustomobject]@{
      FriendlyName = [string]$disk.FriendlyName
      Model = [string]$disk.Model
      BusType = [string]$disk.BusType
      MediaType = [string]$disk.MediaType
      HealthStatus = [string]$disk.HealthStatus
      OperationalStatus = (@($disk.OperationalStatus) -join ', ')
      SizeGB = [math]::Round(([double]$disk.Size / 1GB), 1)
      TemperatureC = $values.Temperature
      WearPercent = $values.Wear
      PowerOnHours = $values.PowerOnHours
      ReadErrorsTotal = $values.ReadErrorsTotal
      WriteErrorsTotal = $values.WriteErrorsTotal
      ReadErrorsUncorrected = $values.ReadErrorsUncorrected
      WriteErrorsUncorrected = $values.WriteErrorsUncorrected
      ReliabilityDataAvailable = ($null -ne $counter)
    }
  }
  return @($results)
}
Export-ModuleMember -Function Get-LighterDiskHealth
