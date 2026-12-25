@echo off
setlocal DisableDelayedExpansion

rem This script is invoked only by the NSIS wrapper while holding the shared
rem Zako management mutex. Keep the lock through both driver and service cleanup.
if /I "%~1"=="remove" goto remove_driver
if /I "%~1"=="keep" goto remove_service
echo ERROR: Invalid Apollo uninstall mode.
exit /b 87

:remove_driver
call "%~dp0uninstall-vmouse.bat"
if errorlevel 1 exit /b 1

:remove_service
call "%~dp0..\service\uninstall-service.bat"
if not errorlevel 1 exit /b 0

rem uninstall-service.bat predates this wrapper and may return the status of
rem "sc delete ApolloService" even when that service was already absent.
rem Accept that case only after verifying that both service names are gone.
sc query ApolloService >nul 2>&1
if not errorlevel 1 (
    echo ERROR: ApolloService still exists after service cleanup.
    exit /b 1
)
sc query sunshinesvc >nul 2>&1
if not errorlevel 1 (
    echo ERROR: Legacy SunshineSvc still exists after service cleanup.
    exit /b 1
)
exit /b 0
