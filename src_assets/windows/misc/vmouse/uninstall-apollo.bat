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
call "%~dp0..\uninstall-service.bat"
exit /b %ERRORLEVEL%
