@echo off
setlocal DisableDelayedExpansion

rem This script is invoked only by the NSIS wrapper while holding the shared
rem Zako management mutex. Keep the lock through both driver and service cleanup.
if /I "%~1"=="remove" (
    call "%~dp0uninstall-vmouse.bat"
    if errorlevel 1 exit /b %ERRORLEVEL%
) else if /I not "%~1"=="keep" (
    echo ERROR: Invalid Apollo uninstall mode.
    exit /b 87
)

call "%~dp0..\uninstall-service.bat"
exit /b %ERRORLEVEL%
