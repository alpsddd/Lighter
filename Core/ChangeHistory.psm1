function Get-LighterChangeHistoryPath {
  $folder = Join-Path $env:LOCALAPPDATA 'Lighter'
  if (-not (Test-Path -LiteralPath $folder)) { New-Item -Path $folder -ItemType Directory -Force | Out-Null }
  Join-Path $folder 'change-history.json'
}

function Add-LighterChangeHistory {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$true)][ValidateSet('applied','restored','failed')][string]$Action,
    [bool]$Reversible=$true,
    [string]$Details=''
  )
  try {
    $path = Get-LighterChangeHistoryPath
    $entries = @()
    if (Test-Path -LiteralPath $path) {
      try { $entries = @(Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { $entries = @() }
    }
    $entry = [pscustomobject]@{
      Id=[guid]::NewGuid().ToString('N')
      Timestamp=(Get-Date).ToString('o')
      Name=$Name
      Action=$Action
      Reversible=$Reversible
      Details=$Details
    }
    $updated = @($entry) + @($entries | Select-Object -First 99)
    $temporary = "$path.tmp"
    $updated | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $temporary -Encoding UTF8
    Move-Item -LiteralPath $temporary -Destination $path -Force
  } catch { }
}

function Get-LighterChangeHistory {
  [CmdletBinding()]
  param([int]$Limit=30)
  try {
    $path = Get-LighterChangeHistoryPath
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    $entries = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    return @($entries | Select-Object -First ([math]::Max(1,[math]::Min(100,$Limit))))
  } catch { return @() }
}

Export-ModuleMember -Function Add-LighterChangeHistory, Get-LighterChangeHistory
