@echo off
setlocal DisableDelayedExpansion
if /I not "%~1"=="install-vmouse.bat" if /I not "%~1"=="uninstall-vmouse.bat" exit /b 87
set "TASK_ID=%~2"
if not defined TASK_ID exit /b 87
set "TASK_STATUS_DIR=%ProgramData%\Apollo\ZakoVirtualMouseTasks"
if not exist "%TASK_STATUS_DIR%" mkdir "%TASK_STATUS_DIR%" >nul 2>&1
if not exist "%TASK_STATUS_DIR%" exit /b 88

call "%~dp0%~1"
set "TASK_EXIT=%ERRORLEVEL%"
set "TASK_RESULT=success"
if not "%TASK_EXIT%"=="0" set "TASK_RESULT=failed:%TASK_EXIT%"
>"%TASK_STATUS_DIR%\%TASK_ID%.status.tmp" echo %TASK_RESULT%
if errorlevel 1 exit /b 89
move /Y "%TASK_STATUS_DIR%\%TASK_ID%.status.tmp" "%TASK_STATUS_DIR%\%TASK_ID%.status" >nul
if errorlevel 1 exit /b 90
exit /b %TASK_EXIT%
