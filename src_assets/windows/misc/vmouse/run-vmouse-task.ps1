param(
  [Parameter(Mandatory = $true)][string]$ScriptPath,
  [Parameter(Mandatory = $true)][string]$TaskId,
  [string]$ScriptMode = ''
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
  if ($leaf -notin @('install-vmouse.bat', 'uninstall-vmouse.bat', 'uninstall-apollo.bat') -or -not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
    throw 'Invalid or missing Zako management script'
  }
  if (($leaf -eq 'uninstall-apollo.bat' -and $ScriptMode -notin @('remove', 'keep')) -or
      ($leaf -ne 'uninstall-apollo.bat' -and $ScriptMode -ne '')) {
    throw 'Invalid Zako uninstaller mode'
  }

  $mutex = [System.Threading.Mutex]::new($false, 'Global\Apollo-ZakoVirtualMouse-Management')
  try {
    $ownsMutex = $mutex.WaitOne(0)
  }
  catch [System.Threading.AbandonedMutexException] {
    $ownsMutex = $true
  }

  if (-not $ownsMutex) {
    $exitCode = 91
    Write-TaskStatus ('failed:' + $exitCode)
  }
  else {
    # Start batch files through cmd.exe explicitly. Start-Process on a .bat
    # relies on ShellExecute/file associations, which are not dependable for
    # a Windows service running in session 0.
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $startInfo.Arguments = '/d /s /c ""' + $ScriptPath + '"' + $(if ($ScriptMode) { ' ' + $ScriptMode }) + '"'
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $process = [System.Diagnostics.Process]::Start($startInfo)
    if ($null -eq $process) { throw 'Unable to start Zako management script' }
    $process.WaitForExit()
    $exitCode = $process.ExitCode
    $process.Dispose()
    if ($null -eq $exitCode) { $exitCode = 1 }

    if ($exitCode -eq 0) {
      Write-TaskStatus 'success'
    }
    else {
      Write-TaskStatus ('failed:' + $exitCode)
    }
  }
}
catch {
  # Never report process success if persisting the terminal task state failed.
  if ($exitCode -eq 0) { $exitCode = 1 }
  try { Write-TaskStatus ('failed:' + $exitCode) } catch {}
}
finally {
  if ($ownsMutex -and $null -ne $mutex) {
    try { $mutex.ReleaseMutex() } catch {}
  }
  if ($null -ne $mutex) { $mutex.Dispose() }
}

exit $exitCode
