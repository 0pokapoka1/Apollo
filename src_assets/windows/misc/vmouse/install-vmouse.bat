@echo off
setlocal enabledelayedexpansion
set "PATH=%SystemRoot%\System32;%SystemRoot%;%SystemRoot%\System32\Wbem;%SystemRoot%\System32\WindowsPowerShell\v1.0"
set "PATHEXT=.COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH;.MSC"
chcp 65001 >nul

rem ============================================================================
rem  Zako Virtual Mouse Driver - Installation Script
rem  UMDF 2.x HID Minidriver for hardware-level virtual mouse
rem ============================================================================

set "DRIVER_DIR=%~dp0driver"
if not exist "%DRIVER_DIR%\ZakoVirtualMouse.inf" (
    rem Release archives may place the driver files next to this script.
    set "DRIVER_DIR=%~dp0"
)
for %%F in (ZakoVirtualMouse.cat ZakoVirtualMouse.cer ZakoVirtualMouse.dll ZakoVirtualMouse.inf) do (
    if not exist "%DRIVER_DIR%\%%F" (
        echo ERROR: Required Zako driver file is missing: "%DRIVER_DIR%\%%F"
        exit /b 1
    )
)

rem Get sunshine root directory
for %%I in ("%~dp0..\..") do set "ROOT_DIR=%%~fI"

set "DIST_DIR=%ROOT_DIR%\tools\vmouse"
set "NEFCON=%ROOT_DIR%\tools\nefconw.exe"

rem Check if nefconw.exe exists
if not exist "%NEFCON%" (
    rem Fallback: try VDD component location
    set "NEFCON=%ROOT_DIR%\tools\vdd\nefconw.exe"
)
if not exist "%NEFCON%" (
    echo ERROR: nefconw.exe not found.
    echo        Expected at: %ROOT_DIR%\tools\nefconw.exe
    exit /b 1
)

rem ----------------------------------------------------------------------------
rem  Sanity check: refuse to install an unstamped INF (UmdfLibraryVersion still
rem  contains the literal "$UMDFVERSION$" placeholder). WUDF coinstaller will
rem  fail with error 87 (ERROR_INVALID_PARAMETER) at DIF_INSTALLDEVICE in that
rem  case, leaving an orphan ROOT\HIDCLASS node and a broken DriverStore entry.
rem ----------------------------------------------------------------------------
findstr /C:"$UMDFVERSION$" "%DRIVER_DIR%\ZakoVirtualMouse.inf" >nul 2>&1
if not errorlevel 1 (
    echo ERROR: Bundled ZakoVirtualMouse.inf is not stamped ^(UmdfLibraryVersion=$UMDFVERSION$^).
    echo        This package will fail to install with error 87.
    echo        Rebuild the driver via stampinf or replace with a stamped package.
    echo        Source: %DRIVER_DIR%\ZakoVirtualMouse.inf
    exit /b 87
)

rem ----------------------------------------------------------------------------
rem  Same driver already active: leave it alone. A reinstall removes the device
rem  node and re-enumerates the HID mouse for nothing. Same = exactly one
rem  Root\ZakoVirtualMouse device, status OK, and its DEVPKEY_Device_DriverVersion
rem  equal to the DriverVer of the bundled INF (installer-ms-inf-driverver-20261109,
rem  installer-ms-devpkey-driverversion-20261109). Exit 2 = same, skip.
rem ----------------------------------------------------------------------------
set "VMOUSE_BUNDLED_INF=%DRIVER_DIR%\ZakoVirtualMouse.inf"
set "VMOUSE_DIST_INF=%DIST_DIR%\ZakoVirtualMouse.inf"
powershell -NoProfile -Command "try { $required = @('ZakoVirtualMouse.cat', 'ZakoVirtualMouse.cer', 'ZakoVirtualMouse.dll', 'ZakoVirtualMouse.inf'); if ($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path (Split-Path -Parent $env:VMOUSE_DIST_INF) $_)) }) { exit 1 }; $l = Select-String -LiteralPath $env:VMOUSE_BUNDLED_INF -Pattern '^\s*DriverVer\s*=' | Select-Object -First 1; if (-not $l) { exit 1 }; $want = [version](($l.Line -split ',')[-1].Trim()); $d = @(Get-PnpDevice -InstanceId 'ROOT\HIDCLASS\*' -ErrorAction SilentlyContinue | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data -contains 'Root\ZakoVirtualMouse' }); if ($d.Count -ne 1 -or $d[0].Status -ne 'OK') { exit 1 }; $have = (Get-PnpDeviceProperty -InstanceId $d[0].InstanceId -KeyName 'DEVPKEY_Device_DriverVersion' -ErrorAction Stop).Data; Write-Output ('Installed Virtual Mouse driver ' + $have + ', bundled ' + $want); if ([version]$have -eq $want) { exit 2 } else { exit 1 } } catch { exit 1 }"
if %ERRORLEVEL% EQU 2 (
    echo The bundled Virtual Mouse driver version is already active; skipping the reinstall.
    exit /b 0
)

rem Skip expensive PnP and DriverStore cleanup on a clean installation.
set "VMOUSE_CLEANUP_REQUIRED=0"
if exist "%DIST_DIR%\ZakoVirtualMouse.inf" set "VMOUSE_CLEANUP_REQUIRED=1"
call :count_vmouse_devices EXISTING_VIRTUAL_MOUSE_DEVICES
if !EXISTING_VIRTUAL_MOUSE_DEVICES! GTR 0 set "VMOUSE_CLEANUP_REQUIRED=1"
set "EXISTING_ZAKO_PACKAGES=0"
for /f %%C in ('powershell -NoProfile -Command "$packages = Get-ChildItem ($env:SystemRoot + '\INF\oem*.inf') -ErrorAction SilentlyContinue | Where-Object { Select-String -Path $_.FullName -Pattern 'ZakoVirtualMouse' -Quiet }; @($packages).Count"') do set "EXISTING_ZAKO_PACKAGES=%%C"
if !EXISTING_ZAKO_PACKAGES! GTR 0 set "VMOUSE_CLEANUP_REQUIRED=1"

rem Copy driver files to target directory
if exist "%DIST_DIR%" (
    rmdir /s /q "%DIST_DIR%"
    if exist "%DIST_DIR%" (
        echo ERROR: Could not clear the previous Zako staging directory.
        exit /b 1
    )
)
mkdir "%DIST_DIR%"
if errorlevel 1 (
    echo ERROR: Could not create the Zako staging directory.
    exit /b 1
)
copy /y "%DRIVER_DIR%\*.*" "%DIST_DIR%" >nul
if errorlevel 1 (
    echo ERROR: Could not copy the Zako driver package into the staging directory.
    exit /b 1
)
for %%F in (ZakoVirtualMouse.cat ZakoVirtualMouse.cer ZakoVirtualMouse.dll ZakoVirtualMouse.inf) do (
    if not exist "%DIST_DIR%\%%F" (
        echo ERROR: Required Zako driver file is missing after copy: %%F
        exit /b 1
    )
)

set "SERVICE_WAS_RUNNING=0"
set "INSTALL_RESULT=0"
if "!VMOUSE_CLEANUP_REQUIRED!"=="1" goto :cleanup_existing_vmouse
echo No existing Virtual Mouse device or payload found; skipping legacy cleanup.
goto :after_existing_vmouse_cleanup

rem ============================================================================
rem  Stop Apollo service to release HID device handle
rem ============================================================================

:cleanup_existing_vmouse
rem Use sc + taskkill (non-blocking) instead of `net stop`, which can block
rem for up to 30 seconds on a stuck stop handler.
echo Stopping Apollo service...
sc query ApolloService >nul 2>&1
if not errorlevel 1 (
    sc query ApolloService | find /I "RUNNING" >nul 2>&1
    if not errorlevel 1 (
        set "SERVICE_WAS_RUNNING=1"
        sc stop ApolloService >nul 2>&1
    )
    taskkill /f /im sunshinesvc.exe >nul 2>&1
    echo Apollo service stopped.
) else (
    echo Apollo service not installed, OK.
)

rem ============================================================================
rem  Cleanup existing installation
rem ============================================================================

echo Cleaning up existing Virtual Mouse driver...

rem Remove ALL existing device nodes. Drive the loop by the actual remaining
rem PnP device count rather than nefcon's exit code, because some nefcon builds
rem print a delete error yet still return success.
set "CLEANUP_COUNT=0"
set "CLEANUP_ITERS=0"
set "CLEANUP_MAX=20"
set "NEFCON_REMOVE_LOG=%temp%\sunshine-vmouse-install-nefcon-remove.log"
call :count_vmouse_devices REMAINING_BEFORE
echo Found !REMAINING_BEFORE! existing Virtual Mouse device node^(s^).
:remove_loop
if !REMAINING_BEFORE! LEQ 0 goto after_remove_loop
if !CLEANUP_ITERS! GEQ !CLEANUP_MAX! (
    echo WARN: Reached max remove iterations !CLEANUP_MAX!; stopping nefcon cleanup.
    goto after_remove_loop
)
set /a CLEANUP_ITERS+=1
"%NEFCON%" --remove-device-node --hardware-id Root\ZakoVirtualMouse --class-guid 745a17a0-74d3-11d0-b6fe-00a0c90f57da > "%NEFCON_REMOVE_LOG%" 2>&1
set "NEFCON_REMOVE_RC=!ERRORLEVEL!"
for %%I in ("%NEFCON_REMOVE_LOG%") do if %%~zI GTR 0 type "%NEFCON_REMOVE_LOG%"
call :count_vmouse_devices REMAINING_AFTER
if !REMAINING_AFTER! LSS !REMAINING_BEFORE! (
    set /a REMOVED_NOW=REMAINING_BEFORE-REMAINING_AFTER
    set /a CLEANUP_COUNT+=REMOVED_NOW
    echo Removed !REMOVED_NOW! device node^(s^), !REMAINING_AFTER! remaining...
    set "REMAINING_BEFORE=!REMAINING_AFTER!"
    goto remove_loop
)
if !NEFCON_REMOVE_RC! GEQ 1 (
    echo WARN: nefcon returned !NEFCON_REMOVE_RC! with !REMAINING_AFTER! device node^(s^) still present; falling back to pnputil cleanup.
) else (
    echo WARN: nefcon did not reduce the remaining device count; falling back to pnputil cleanup.
)
set "REMAINING_BEFORE=!REMAINING_AFTER!"
:after_remove_loop
if exist "%NEFCON_REMOVE_LOG%" del /f /q "%NEFCON_REMOVE_LOG%" >nul 2>&1
echo Removed !CLEANUP_COUNT! device node(s) via nefcon.

rem Fallback: use pnputil to remove any remaining device instances
for /f "tokens=*" %%d in ('powershell -NoProfile -Command ^
    "Get-PnpDevice -InstanceId 'ROOT\HIDCLASS\*' -ErrorAction SilentlyContinue | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data -contains 'Root\ZakoVirtualMouse' } | ForEach-Object { $_.InstanceId }"') do (
    echo Removing remaining device: %%d
    pnputil /remove-device "%%d" >nul 2>&1
)
call :wait_for_vmouse_removal 20
call :count_vmouse_devices REMAINING_AFTER_PNPUTIL
if !REMAINING_AFTER_PNPUTIL! GTR 0 (
    echo ERROR: !REMAINING_AFTER_PNPUTIL! device node^(s^) remain after cleanup.
    echo Aborting Zako update to avoid installing over an existing device node.
    set "INSTALL_RESULT=1"
    goto :restart_apollo_service
) else (
    echo All existing device nodes removed.
)

rem Uninstall previous driver
"%NEFCON%" --uninstall-driver --inf-path "%DIST_DIR%\ZakoVirtualMouse.inf"
if not errorlevel 1 (
    echo Successfully uninstalled previous driver
) else (
    echo No previous driver found, OK.
)

rem Clean up stale driver packages from DriverStore (locale-independent).
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; try { $packages = @(Get-ChildItem ($env:SystemRoot + '\INF\oem*.inf') | Where-Object { Select-String -Path $_.FullName -Pattern 'ZakoVirtualMouse' -Quiet }); foreach ($package in $packages) { Write-Host ('Removing stale driver package: ' + $package.Name); pnputil /delete-driver $package.Name /force | Out-Null }; $remaining = @(Get-ChildItem ($env:SystemRoot + '\INF\oem*.inf') | Where-Object { Select-String -Path $_.FullName -Pattern 'ZakoVirtualMouse' -Quiet }); if ($remaining.Count -gt 0) { [Console]::Error.WriteLine('DriverStore still contains ' + $remaining.Count + ' stale Zako package(s).'); exit 1 }; exit 0 } catch { [Console]::Error.WriteLine($_); exit 1 }"
if errorlevel 1 (
    echo ERROR: Could not remove all previous Zako DriverStore packages. Aborting update.
    set "INSTALL_RESULT=1"
    goto :restart_apollo_service
)

rem ============================================================================
rem  Install Certificate and Driver
rem ============================================================================

:after_existing_vmouse_cleanup
rem Install certificate to Trusted Root and Trusted Publisher stores
set "CERTIFICATE=%DIST_DIR%\ZakoVirtualMouse.cer"
if exist "%CERTIFICATE%" (
    echo Installing driver certificate...
    certutil -addstore -f root "%CERTIFICATE%"
    certutil -addstore -f TrustedPublisher "%CERTIFICATE%"
)

rem Create device node and install driver.
echo Installing Virtual Mouse driver...
"%NEFCON%" --create-device-node --hardware-id Root\ZakoVirtualMouse --class-name HIDClass --class-guid 745a17a0-74d3-11d0-b6fe-00a0c90f57da
set "INSTALL_RESULT=!ERRORLEVEL!"
if "!INSTALL_RESULT!"=="0" (
    "%NEFCON%" --install-driver --inf-path "%DIST_DIR%\ZakoVirtualMouse.inf"
    set "INSTALL_RESULT=!ERRORLEVEL!"
    if not "!INSTALL_RESULT!"=="0" (
        echo nefcon driver install failed with error !INSTALL_RESULT!, trying pnputil fallback...
        pnputil /add-driver "%DIST_DIR%\ZakoVirtualMouse.inf" /install
        set "INSTALL_RESULT=!ERRORLEVEL!"
    )
)

rem Verify the actual PnP device, status, and active driver version before success.
if "!INSTALL_RESULT!"=="0" (
    powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; try { $line = Select-String -LiteralPath $env:VMOUSE_BUNDLED_INF -Pattern '^\s*DriverVer\s*=' | Select-Object -First 1; if (-not $line) { throw 'Bundled INF has no DriverVer' }; $want = [version](($line.Line -split ',')[-1].Trim()); for ($attempt = 0; $attempt -lt 20; $attempt++) { $devices = @(Get-PnpDevice -InstanceId 'ROOT\HIDCLASS\*' -ErrorAction SilentlyContinue | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data -contains 'Root\ZakoVirtualMouse' }); if ($devices.Count -eq 1 -and $devices[0].Status -eq 'OK') { $versionProperty = Get-PnpDeviceProperty -InstanceId $devices[0].InstanceId -KeyName 'DEVPKEY_Device_DriverVersion' -ErrorAction SilentlyContinue; if ($versionProperty -and [version]$versionProperty.Data -eq $want) { exit 0 } }; Start-Sleep -Milliseconds 500 }; throw 'Windows did not enumerate exactly one healthy Zako device with the bundled driver version' } catch { [Console]::Error.WriteLine($_); exit 1 }"
    if errorlevel 1 (
        echo ERROR: Windows did not confirm a healthy Zako device with the bundled driver version.
        set "INSTALL_RESULT=1"
    )
)

if "!INSTALL_RESULT!"=="0" (
    echo Virtual Mouse driver installation and PnP verification completed successfully!
) else (
    echo Virtual Mouse driver installation or verification failed with error !INSTALL_RESULT!
    echo Recent SetupAPI lines for ZakoVirtualMouse:
    powershell -NoProfile -Command "Select-String -Path ($env:SystemRoot + '\INF\setupapi.dev.log') -Pattern 'ZakoVirtualMouse','Root\\ZakoVirtualMouse','ROOT\\HIDCLASS' -CaseSensitive:$false -ErrorAction SilentlyContinue | Select-Object -Last 100 | ForEach-Object { $_.Line }"
    echo Rolling back: removing device node and DriverStore package...
    "%NEFCON%" --remove-device-node --hardware-id Root\ZakoVirtualMouse --class-guid 745a17a0-74d3-11d0-b6fe-00a0c90f57da
    for /f "tokens=*" %%d in ('powershell -NoProfile -Command ^
        "Get-PnpDevice -InstanceId 'ROOT\HIDCLASS\*' -ErrorAction SilentlyContinue | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data -contains 'Root\ZakoVirtualMouse' } | ForEach-Object { $_.InstanceId }"') do (
        echo Removing rollback device: %%d
        pnputil /remove-device "%%d" >nul 2>&1
    )
    call :wait_for_vmouse_removal 20
    call :count_vmouse_devices ROLLBACK_REMAINING
    if !ROLLBACK_REMAINING! GTR 0 (
        echo WARNING: !ROLLBACK_REMAINING! Zako device node^(s^) remain after rollback.
    )
    powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; try { $packages = @(Get-ChildItem ($env:SystemRoot + '\INF\oem*.inf') | Where-Object { Select-String -Path $_.FullName -Pattern 'ZakoVirtualMouse' -Quiet }); foreach ($package in $packages) { pnputil /delete-driver $package.Name /force | Out-Null }; $remaining = @(Get-ChildItem ($env:SystemRoot + '\INF\oem*.inf') | Where-Object { Select-String -Path $_.FullName -Pattern 'ZakoVirtualMouse' -Quiet }); if ($remaining.Count -gt 0) { throw ('Rollback left ' + $remaining.Count + ' Zako DriverStore package(s)') }; exit 0 } catch { [Console]::Error.WriteLine($_); exit 1 }"
    if errorlevel 1 (
        echo WARNING: Rollback could not remove every Zako DriverStore package. Keep the installer files for retry.
    )
)

rem ============================================================================
rem  Restart Apollo service if it was running before
rem ============================================================================

:restart_apollo_service
if "!SERVICE_WAS_RUNNING!"=="1" (
    sc query ApolloService >nul 2>&1
    if not errorlevel 1 (
        echo Restarting Apollo service...
        sc start ApolloService >nul 2>&1
    )
)

exit /b !INSTALL_RESULT!

:count_vmouse_devices
setlocal
set "COUNT=0"
for /f %%C in ('powershell -NoProfile -Command ^
    "$devices = Get-PnpDevice -InstanceId 'ROOT\HIDCLASS\*' -ErrorAction SilentlyContinue | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue).Data -contains 'Root\ZakoVirtualMouse' }; @($devices).Count"') do set "COUNT=%%C"
endlocal & set "%~1=%COUNT%"
exit /b 0

:wait_for_vmouse_removal
setlocal enabledelayedexpansion
set "MAX_POLLS=%~1"
for /l %%P in (1,1,!MAX_POLLS!) do (
    call :count_vmouse_devices REMAINING_VIRTUAL_MOUSE_DEVICES
    if !REMAINING_VIRTUAL_MOUSE_DEVICES! LEQ 0 goto :vmouse_removed
    powershell -NoProfile -Command "Start-Sleep -Milliseconds 250"
)
endlocal & exit /b 1

:vmouse_removed
endlocal & exit /b 0
