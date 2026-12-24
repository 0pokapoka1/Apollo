@echo off
setlocal DisableDelayedExpansion

set "SERVICE_CONFIG_DIR=%LOCALAPPDATA%\SudoMaker\Apollo"
set "SERVICE_CONFIG_FILE=%SERVICE_CONFIG_DIR%\service_start_type.txt"
setlocal EnableDelayedExpansion

rem Preserve the existing ApolloService startup mode before deleting it.
sc qc ApolloService >nul 2>&1
if not errorlevel 1 (
    if not exist "%SERVICE_CONFIG_DIR%\" mkdir "%SERVICE_CONFIG_DIR%"
    if errorlevel 1 (
        echo ERROR: Could not create the Apollo service configuration directory.
        exit /b 1
    )

    set "CURRENT_START_TYPE="
    for /f "tokens=3" %%i in ('sc qc ApolloService ^| findstr /C:"START_TYPE"') do set "CURRENT_START_TYPE=%%i"
    if "!CURRENT_START_TYPE!"=="" (
        echo ERROR: Could not read the Apollo service startup mode; refusing to remove the service.
        exit /b 1
    )

    set "CONTENT=!CURRENT_START_TYPE!"
    if "!CURRENT_START_TYPE!"=="2" (
        sc qc ApolloService | findstr /C:"(DELAYED)" >nul
        if not errorlevel 1 set "CONTENT=2-delayed"
    )
    >"%SERVICE_CONFIG_FILE%" echo !CONTENT!
    if errorlevel 1 (
        echo ERROR: Could not preserve the Apollo service startup mode.
        exit /b 1
    )
)

rem Stop and remove the legacy service first, then ApolloService.
call :remove_service sunshinesvc
if errorlevel 1 exit /b 1

call :remove_service ApolloService
if errorlevel 1 exit /b 1

exit /b 0

:remove_service
set "SERVICE_TO_REMOVE=%~1"
sc query "!SERVICE_TO_REMOVE!" >nul 2>&1
if errorlevel 1 (
    echo Service !SERVICE_TO_REMOVE! is not installed.
    exit /b 0
)

sc query "!SERVICE_TO_REMOVE!" | find /I "STOPPED" >nul 2>&1
if errorlevel 1 (
    echo Stopping service !SERVICE_TO_REMOVE!...
    sc stop "!SERVICE_TO_REMOVE!" >nul 2>&1
    rem A stop request may report failure if the service changed state concurrently.
    rem Verify the actual SCM state rather than trusting that request's exit code.
)

set "SERVICE_STOPPED=0"
for /L %%I in (1,1,30) do (
    sc query "!SERVICE_TO_REMOVE!" | find /I "STOPPED" >nul 2>&1
    if not errorlevel 1 (
        set "SERVICE_STOPPED=1"
        goto service_stop_checked
    )
    timeout /t 1 /nobreak >nul 2>&1
)
:service_stop_checked
if not "!SERVICE_STOPPED!"=="1" (
    echo ERROR: Service !SERVICE_TO_REMOVE! did not reach STOPPED state; refusing to delete it.
    exit /b 1
)

sc delete "!SERVICE_TO_REMOVE!" >nul 2>&1
if errorlevel 1 (
    echo ERROR: Could not delete service !SERVICE_TO_REMOVE!.
    exit /b 1
)

rem SCM may keep a deleted service marked for deletion while handles are open.
for /L %%I in (1,1,30) do (
    sc query "!SERVICE_TO_REMOVE!" >nul 2>&1
    if errorlevel 1 goto service_delete_verified
    timeout /t 1 /nobreak >nul 2>&1
)
sc query "!SERVICE_TO_REMOVE!" >nul 2>&1
if not errorlevel 1 (
    echo ERROR: Service !SERVICE_TO_REMOVE! is still registered after deletion.
    exit /b 1
)

:service_delete_verified
echo Service !SERVICE_TO_REMOVE! stopped and deletion verified.
exit /b 0
