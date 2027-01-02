function Get-LighterWingetOutput {
  param([string[]]$Arguments)
  $command = Get-Command winget.exe -ErrorAction SilentlyContinue
  if (-not $command) {
    return [pscustomobject]@{ Text=''; ExitCode=-1; Error='WinGet bulunamadı. Microsoft App Installer durumunu kontrol et.|WinGet was not found. Check Microsoft App Installer.|WinGet не найден. Проверьте Microsoft App Installer.' }
  }
  try {
    $output = & $command.Source @Arguments 2>&1 | Out-String
    $code = $LASTEXITCODE
    return [pscustomobject]@{ Text=[string]$output; ExitCode=[int]$code; Error='' }
  } catch {
    return [pscustomobject]@{ Text=''; ExitCode=-1; Error=$_.Exception.Message }
  }
}

function ConvertFrom-LighterWingetTable {
  param([string]$Text)
  $lines = @($Text -split '\r?\n')
  $headerIndex = -1
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '(?i)\bName\b' -and $lines[$i] -match '(?i)\bId\b' -and $lines[$i] -match '(?i)\bVersion\b') {
      $headerIndex = $i
      break
    }
  }
  if ($headerIndex -lt 0) { return @() }
  $header = [string]$lines[$headerIndex]
  $idMatch = [regex]::Match($header,'(?i)(?<!\S)Id(?=\s)')
  $versionMatch = [regex]::Match($header,'(?i)(?<!\S)Version(?=\s)')
  $availableMatch = [regex]::Match($header,'(?i)(?<!\S)Available(?=\s)')
  $sourceMatch = [regex]::Match($header,'(?i)(?<!\S)Source(?=\s|$)')
  if (-not $idMatch.Success -or -not $versionMatch.Success) { return @() }

  $idStart = $idMatch.Index
  $versionStart = $versionMatch.Index
  $availableStart = if ($availableMatch.Success) { $availableMatch.Index } else { -1 }
  $sourceStart = if ($sourceMatch.Success) { $sourceMatch.Index } else { -1 }
  $items = New-Object System.Collections.Generic.List[object]

  for ($i=$headerIndex+1; $i -lt $lines.Count; $i++) {
    $line = [string]$lines[$i]
    if ([string]::IsNullOrWhiteSpace($line) -or $line.Trim() -match '^-{3,}$') { continue }
    if ($line.TrimStart() -match '^(?i:No installed|No available|No package|No applicable|No upgrade)') { continue }
    if ($line.Length -le $idStart) { continue }

    $name = $line.Substring(0,[math]::Min($idStart,$line.Length)).Trim()
    $idEnd = if ($versionStart -gt $idStart) { $versionStart } else { $line.Length }
    $packageId = $line.Substring($idStart,[math]::Max(0,[math]::Min($idEnd,$line.Length)-$idStart)).Trim()
    if ($packageId -notmatch '^[A-Za-z0-9][A-Za-z0-9._+:-]{1,}$') { continue }

    $versionEnd = if ($availableStart -gt $versionStart) { $availableStart } elseif ($sourceStart -gt $versionStart) { $sourceStart } else { $line.Length }
    $version = if ($line.Length -gt $versionStart) { $line.Substring($versionStart,[math]::Max(0,[math]::Min($versionEnd,$line.Length)-$versionStart)).Trim() } else { '' }
    $available = ''
    if ($availableStart -gt 0 -and $line.Length -gt $availableStart) {
      $availableEnd = if ($sourceStart -gt $availableStart) { $sourceStart } else { $line.Length }
      $available = $line.Substring($availableStart,[math]::Max(0,[math]::Min($availableEnd,$line.Length)-$availableStart)).Trim()
    }
    $source = ''
    if ($sourceStart -gt 0 -and $line.Length -gt $sourceStart) { $source = $line.Substring($sourceStart).Trim() }

    $items.Add([pscustomobject]@{ Name=$name; Id=$packageId; Version=$version; AvailableVersion=$available; Source=$source })
  }
  return $items.ToArray()
}

function Get-LighterAppInventory {
  [CmdletBinding()]
  param()
  $installedResult = Get-LighterWingetOutput -Arguments @('list','--accept-source-agreements','--disable-interactivity')
  if ($installedResult.ExitCode -lt 0) {
    return [pscustomobject]@{ Installed=@(); Updates=@(); Error=$installedResult.Error; ScannedAt=(Get-Date).ToString('o') }
  }
  $updatesResult = Get-LighterWingetOutput -Arguments @('list','--upgrade-available','--accept-source-agreements','--disable-interactivity')
  $installed = @(ConvertFrom-LighterWingetTable -Text $installedResult.Text)
  $updates = @(ConvertFrom-LighterWingetTable -Text $updatesResult.Text)
  $errorText = ''
  if ($updatesResult.ExitCode -ne 0 -and $updates.Count -eq 0) { $errorText = $updatesResult.Error }
  [pscustomobject]@{ Installed=$installed; Updates=$updates; Error=$errorText; ScannedAt=(Get-Date).ToString('o') }
}

Export-ModuleMember -Function Get-LighterAppInventory, ConvertFrom-LighterWingetTable
