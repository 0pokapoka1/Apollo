param(
  [Parameter(Mandatory = $true)][string]$ScriptPath,
  [Parameter(Mandatory = $true)][string]$TaskId
)

$ErrorActionPreference = 'Stop'
$statusDirectory = Join-Path $env:ProgramData 'Apollo\ZakoVirtualMouseTasks'
$statusPath = Join-Path $statusDirectory ($TaskId + '.status')
$tempPath = $statusPath + '.tmp'
$mutex = $null
$ownsMutex = $false
$exitCode = 1

function Write-TaskStatus([string]$Value) {
  [System.IO.Directory]::CreateDirectory($statusDirectory) | Out-Null
  [System.IO.File]::WriteAllText($tempPath, $Value + [Environment]::NewLine, [System.Text.Encoding]::ASCII)
  Move-Item -LiteralPath $tempPath -Destination $statusPath -Force
}

try {
  if ($TaskId -notmatch '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') {
    throw 'Invalid task identifier'
  }
  $leaf = [System.IO.Path]::GetFileName($ScriptPath)
  if ($leaf -notin @('install-vmouse.bat', 'uninstall-vmouse.bat') -or -not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
    throw 'Invalid or missing Zako management script'
  }

  $mutex = New-Object System.Threading.Mutex($false, 'Global\Apollo-ZakoVirtualMouse-Management')
  try {
    $ownsMutex = $mutex.WaitOne(0)
  }
  catch [System.Threading.AbandonedMutexException] {
    $ownsMutex = $true
  }

  if (-not $ownsMutex) {
    $exitCode = 91
    Write-TaskStatus ('failed:' + $exitCode)
    exit $exitCode
  }

  & $env:ComSpec /d /s /c ('"' + $ScriptPath + '"')
  $exitCode = $LASTEXITCODE
  if ($null -eq $exitCode) { $exitCode = 1 }
  if ($exitCode -eq 0) {
    Write-TaskStatus 'success'
  }
  else {
    Write-TaskStatus ('failed:' + $exitCode)
  }
  exit $exitCode
}
catch {
  try { Write-TaskStatus ('failed:' + $exitCode) } catch {}
  exit $exitCode
}
finally {
  if ($ownsMutex -and $null -ne $mutex) {
    try { $mutex.ReleaseMutex() } catch {}
  }
  if ($null -ne $mutex) { $mutex.Dispose() }
}
