@echo off
setlocal DisableDelayedExpansion

rem Serialize the complete NSIS uninstall sequence with web-initiated Zako tasks.
if /I not "%~1"=="remove" if /I not "%~1"=="keep" exit /b 87
set "UNINSTALL_MODE=%~1"
set "TASK_ID="
for /f "usebackq delims=" %%I in (`"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "[guid]::NewGuid().ToString()"`) do set "TASK_ID=%%I"
if not defined TASK_ID (
    echo ERROR: Could not create a Zako cleanup task identifier.
    exit /b 87
)

call "%~dp0run-vmouse-task.bat" uninstall-apollo.bat "%TASK_ID%" "%UNINSTALL_MODE%"
set "RESULT=%ERRORLEVEL%"

rem This task is synchronous and no UI needs to resume it after NSIS exits.
if defined ProgramData if exist "%ProgramData%\Apollo\ZakoVirtualMouseTasks\%TASK_ID%.status" del /f /q "%ProgramData%\Apollo\ZakoVirtualMouseTasks\%TASK_ID%.status" >nul 2>&1
if defined ProgramData if exist "%ProgramData%\Apollo\ZakoVirtualMouseTasks" rmdir "%ProgramData%\Apollo\ZakoVirtualMouseTasks" >nul 2>&1
exit /b %RESULT%
