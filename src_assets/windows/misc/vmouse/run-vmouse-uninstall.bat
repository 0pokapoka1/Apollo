@echo off
setlocal DisableDelayedExpansion

rem Run the NSIS-triggered Zako removal under the same cross-process mutex
rem used by the web UI, so an in-flight install/reset cannot race the uninstaller.
set "TASK_ID="
for /f "usebackq delims=" %%I in (`"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "[guid]::NewGuid().ToString()"`) do set "TASK_ID=%%I"
if not defined TASK_ID (
    echo ERROR: Could not create a Zako cleanup task identifier.
    exit /b 87
)

call "%~dp0run-vmouse-task.bat" uninstall-vmouse.bat "%TASK_ID%"
set "RESULT=%ERRORLEVEL%"

rem This task is synchronous and no UI needs to resume it after NSIS exits.
if defined ProgramData if exist "%ProgramData%\Apollo\ZakoVirtualMouseTasks\%TASK_ID%.status" del /f /q "%ProgramData%\Apollo\ZakoVirtualMouseTasks\%TASK_ID%.status" >nul 2>&1

if defined ProgramData if exist "%ProgramData%\Apollo\ZakoVirtualMouseTasks" rmdir "%ProgramData%\Apollo\ZakoVirtualMouseTasks" >nul 2>&1
exit /b %RESULT%
