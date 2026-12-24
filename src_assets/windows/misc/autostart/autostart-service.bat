@echo off
setlocal

rem Set the service to auto-start and ensure it is running for this session.
sc config ApolloService start= auto
if errorlevel 1 (
    echo ERROR: Could not configure ApolloService for automatic startup.
    exit /b 1
)

net start ApolloService
if errorlevel 1 (
    sc query ApolloService | find /I "RUNNING" >nul 2>&1
    if errorlevel 1 (
        echo ERROR: ApolloService could not be started after enabling automatic startup.
        exit /b 1
    )
)

sc query ApolloService | find /I "RUNNING" >nul 2>&1
if errorlevel 1 (
    echo ERROR: ApolloService did not reach RUNNING state.
    exit /b 1
)

echo ApolloService is configured for automatic startup and is running.
exit /b 0
