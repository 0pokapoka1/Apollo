@echo off
setlocal enabledelayedexpansion

set "SERVICE_CONFIG_DIR=%LOCALAPPDATA%\SudoMaker\Apollo"
set "SERVICE_CONFIG_FILE=%SERVICE_CONFIG_DIR%\service_start_type.txt"

rem Save the current service start type to a file if the service exists
sc qc ApolloService >nul 2>&1
if %ERRORLEVEL%==0 (
    if not exist "%SERVICE_CONFIG_DIR%\" mkdir "%SERVICE_CONFIG_DIR%\"

    rem Get the start type
    for /f "tokens=3" %%i in ('sc qc ApolloService ^| findstr /C:"START_TYPE"') do (
        set "CURRENT_START_TYPE=%%i"
    )

    rem Set the content to write
    if "!CURRENT_START_TYPE!"=="2" (
        sc qc ApolloService | findstr /C:"(DELAYED)" >nul
        if !ERRORLEVEL!==0 (
            set "CONTENT=2-delayed"
        ) else (
            set "CONTENT=2"
        )
    ) else if "!CURRENT_START_TYPE!" NEQ "" (
        set "CONTENT=!CURRENT_START_TYPE!"
    ) else (
        set "CONTENT=unknown"
    )

    rem Write content to file
    echo !CONTENT!> "%SERVICE_CONFIG_FILE%"
)

rem Stop and delete the legacy SunshineSvc service, if it is still registered.
call :remove_service sunshinesvc
if errorlevel 1 exit /b 1

rem Stop and delete ApolloService, if it is still registered.
call :remove_service ApolloService
if errorlevel 1 exit /b 1

exit /b 0

:remove_service
rem SCM error 1060 means the service is already absent; this is an idempotent
rem uninstall, not a reason to abort removal of the remaining Apollo files.
sc query "%~1" 2>&1 | findstr /C:"1060" >nul
if not errorlevel 1 exit /b 0

net stop "%~1" >nul 2>&1
sc delete "%~1" >nul 2>&1
if not errorlevel 1 exit /b 0

rem A concurrent removal may have completed after the initial query.
sc query "%~1" 2>&1 | findstr /C:"1060" >nul
if not errorlevel 1 exit /b 0

echo ERROR: Could not remove service "%~1".
exit /b 1
