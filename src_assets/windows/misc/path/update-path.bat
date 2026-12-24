@echo off
setlocal

if "%~1"=="" (
    echo Usage: %0 [add^|remove]
    exit /b 1
)

rem Resolve the Apollo root without delayed expansion so literal ! characters
rem in installation paths are preserved.
for %%I in ("%~dp0..") do set "ROOT_DIR=%%~fI"
set "APOLLO_PATH_ROOT=%ROOT_DIR%"
set "APOLLO_PATH_MODE=%~1"

powershell.exe -NoProfile -Command "& {
    try {
        $ErrorActionPreference = 'Stop'
        $keyPath = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
        $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($keyPath, $true)
        if ($null -eq $key) { throw 'Could not open the system environment registry key for writing.' }
        try {
            $current = $key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            if ($null -eq $current) { throw 'Could not read the system PATH registry value.' }
            $entries = @(([string]$current) -split ';')
            $managed = @($env:APOLLO_PATH_ROOT, (Join-Path $env:APOLLO_PATH_ROOT 'tools'))
            if ($env:APOLLO_PATH_MODE -ieq 'add') {
                foreach ($dir in $managed) {
                    $found = $false
                    foreach ($entry in $entries) {
                        $quote = [char]34; if ($entry.Trim().Trim($quote) -ieq $dir) { $found = $true; break }
                    }
                    if (-not $found) { $entries += $dir; Write-Output ('Adding to PATH: ' + $dir) }
                    else { Write-Output ('Already in PATH: ' + $dir) }
                }
            } elseif ($env:APOLLO_PATH_MODE -ieq 'remove') {
                $entries = @($entries | Where-Object {
                    $quote = [char]34; $entry = $_.Trim().Trim($quote)
                    $keep = $true
                    foreach ($dir in $managed) { if ($entry -ieq $dir) { $keep = $false; break } }
                    $keep
                })
                Write-Output 'Removed exact Apollo PATH entries where present.'
            } else {
                throw ('Unknown parameter: ' + $env:APOLLO_PATH_MODE)
            }
            $newPath = [string]::Join(';', $entries)
            if ($newPath -cne [string]$current) {
                $key.SetValue('Path', $newPath, [Microsoft.Win32.RegistryValueKind]::ExpandString)
                Write-Output 'System PATH updated successfully.'
            } else {
                Write-Output 'No changes needed to system PATH.'
            }
        } finally { $key.Dispose() }
        exit 0
    } catch {
        [Console]::Error.WriteLine($_.Exception.Message)
        exit 1
    }
}";
exit /b %ERRORLEVEL%
