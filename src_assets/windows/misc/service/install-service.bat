@echo off
setlocal DisableDelayedExpansion

for %%I in ("%~dp0\..") do set "ROOT_DIR=%%~fI"
set "SERVICE_NAME=ApolloService"
set "SERVICE_BIN=%ROOT_DIR%\tools\sunshinesvc.exe"
set "SERVICE_CONFIG_DIR=%LOCALAPPDATA%\SudoMaker\Apollo"
set "SERVICE_CONFIG_FILE=%SERVICE_CONFIG_DIR%\service_start_type.txt"
set "SERVICE_START_TYPE=demand"
setlocal EnableDelayedExpansion

if not exist "!SERVICE_BIN!" (
    echo ERROR: Apollo service executable is missing: !SERVICE_BIN!
    exit /b 1
)

rem Remove the legacy service only after confirming it has stopped.
call :stop_and_delete_service sunshinesvc
if errorlevel 1 exit /b 1

rem Restore the previous startup mode saved by the uninstaller.
if exist "!SERVICE_CONFIG_FILE!" (
    set "SAVED_START_TYPE="
    for /f "usebackq delims=" %%a in ("!SERVICE_CONFIG_FILE!") do set "SAVED_START_TYPE=%%a"
    if "!SAVED_START_TYPE!"=="2-delayed" (
        set "SERVICE_START_TYPE=delayed-auto"
    ) else if "!SAVED_START_TYPE!"=="2" (
        set "SERVICE_START_TYPE=auto"
    ) else if "!SAVED_START_TYPE!"=="3" (
        set "SERVICE_START_TYPE=demand"
    ) else if "!SAVED_START_TYPE!"=="4" (
        set "SERVICE_START_TYPE=disabled"
    )
)

rem Reconfigure an existing service only after it has stopped, or create a new one.
sc qc "%SERVICE_NAME%" >nul 2>&1
if not errorlevel 1 (
    call :stop_service "%SERVICE_NAME%"
    if errorlevel 1 exit /b 1
    sc config "%SERVICE_NAME%" binPath= "\"%SERVICE_BIN%\"" start= %SERVICE_START_TYPE%
) else (
    sc create "%SERVICE_NAME%" binPath= "\"%SERVICE_BIN%\"" start= %SERVICE_START_TYPE% DisplayName= "Apollo Service"
)
if errorlevel 1 (
    echo ERROR: Could not create or configure %SERVICE_NAME%.
    exit /b 1
)

sc description "%SERVICE_NAME%" "Apollo is a self-hosted game stream host for Moonlight."
if errorlevel 1 (
    echo ERROR: Could not set the Apollo service description.
    exit /b 1
)

rem A previously disabled service is an explicit user choice: leave it stopped.
if /i "%SERVICE_START_TYPE%"=="disabled" (
    echo Apollo service configured as disabled; leaving it stopped as requested.
) else (
    net start "%SERVICE_NAME%"
    if errorlevel 1 (
        echo ERROR: Could not start %SERVICE_NAME%.
        exit /b 1
    )
    set "SERVICE_RUNNING=0"
    for /L %%I in (1,1,30) do (
        if "!SERVICE_RUNNING!"=="0" (
            sc query "%SERVICE_NAME%" | find /I "RUNNING" >nul 2>&1
            if not errorlevel 1 set "SERVICE_RUNNING=1"
            if "!SERVICE_RUNNING!"=="0" timeout /t 1 /nobreak >nul 2>&1
        )
    )
    if not "!SERVICE_RUNNING!"=="1" (
        echo ERROR: Apollo service did not reach RUNNING state.
        exit /b 1
    )
)

if exist "!SERVICE_CONFIG_FILE!" del /f /q "!SERVICE_CONFIG_FILE!"
echo Apollo service configuration completed successfully.
exit /b 0

:stop_and_delete_service
set "SERVICE_TO_REMOVE=%~1"
sc query "%SERVICE_TO_REMOVE%" >nul 2>&1
if errorlevel 1 exit /b 0
call :stop_service "%SERVICE_TO_REMOVE%"
if errorlevel 1 exit /b 1
sc delete "%SERVICE_TO_REMOVE%" >nul 2>&1
if errorlevel 1 (
    echo ERROR: Could not delete legacy service %SERVICE_TO_REMOVE%.
    exit /b 1
)
for /L %%I in (1,1,30) do (
    sc query "%SERVICE_TO_REMOVE%" >nul 2>&1
    if errorlevel 1 goto legacy_service_deleted
    timeout /t 1 /nobreak >nul 2>&1
)
sc query "%SERVICE_TO_REMOVE%" >nul 2>&1
if not errorlevel 1 (
    echo ERROR: Legacy service %SERVICE_TO_REMOVE% remains registered.
    exit /b 1
)
:legacy_service_deleted
exit /b 0

:stop_service
set "SERVICE_TO_STOP=%~1"
sc query "%SERVICE_TO_STOP%" >nul 2>&1
if errorlevel 1 exit /b 0
sc query "%SERVICE_TO_STOP%" | find /I "STOPPED" >nul 2>&1
if not errorlevel 1 exit /b 0
sc stop "%SERVICE_TO_STOP%" >nul 2>&1
set "SERVICE_STOPPED=0"
for /L %%I in (1,1,30) do (
    sc query "%SERVICE_TO_STOP%" | find /I "STOPPED" >nul 2>&1
    if not errorlevel 1 (
        set "SERVICE_STOPPED=1"
        goto service_stop_verified
    )
    timeout /t 1 /nobreak >nul 2>&1
)
:service_stop_verified
if not "!SERVICE_STOPPED!"=="1" (
    echo ERROR: Service %SERVICE_TO_STOP% did not stop.
    exit /b 1
)
exit /b 0
