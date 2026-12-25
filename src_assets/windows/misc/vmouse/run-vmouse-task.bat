@echo off
setlocal DisableDelayedExpansion
if /I not "%~1"=="install-vmouse.bat" if /I not "%~1"=="uninstall-vmouse.bat" if /I not "%~1"=="uninstall-apollo.bat" exit /b 87
if /I "%~1"=="uninstall-apollo.bat" if /I not "%~3"=="remove" if /I not "%~3"=="keep" exit /b 87
if /I not "%~1"=="uninstall-apollo.bat" if not "%~3"=="" exit /b 87
set "TASK_ID=%~2"
if not defined TASK_ID exit /b 87
set "TASK_STATUS_DIR=%ProgramData%\Apollo\ZakoVirtualMouseTasks"
if not exist "%TASK_STATUS_DIR%" mkdir "%TASK_STATUS_DIR%" >nul 2>&1
if not exist "%TASK_STATUS_DIR%" exit /b 88

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-vmouse-task.ps1" "%~dp0%~1" "%TASK_ID%" "%~3"
exit /b %ERRORLEVEL%
