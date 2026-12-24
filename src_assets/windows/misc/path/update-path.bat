@echo off
setlocal EnableDelayedExpansion

rem Check if parameter is provided
if "%~1"=="" (
    echo Usage: %0 [add^|remove]
    echo   add    - Adds Apollo directories to system PATH
    echo   remove - Removes Apollo directories from system PATH
    exit /b 1
)

rem Get Apollo root directory
for %%I in ("%~dp0\..") do set "ROOT_DIR=%%~fI"
echo Apollo root directory: !ROOT_DIR!

rem Define directories to add to path
set "PATHS_TO_MANAGE[0]=!ROOT_DIR!"
set "PATHS_TO_MANAGE[1]=!ROOT_DIR!\tools"

rem System path registry location
set "KEY_NAME=HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment"
set "VALUE_NAME=Path"

rem Get the current path
for /f "tokens=2*" %%A in ('reg query "%KEY_NAME%" /v "%VALUE_NAME%" 2^>nul') do set "CURRENT_PATH=%%B"
if not defined CURRENT_PATH (
    echo ERROR: Could not read the system PATH registry value.
    exit /b 1
)
echo Current path: !CURRENT_PATH!

rem Check if adding to path
if /i "%~1"=="add" (
    set "NEW_PATH=!CURRENT_PATH!"

    rem Process each directory to add
    for /L %%i in (0,1,1) do (
        set "DIR_TO_ADD=!PATHS_TO_MANAGE[%%i]!"

        rem Compare complete PATH entries, not substrings such as Apollo2.
        set "FOUND=0"
        for %%p in ("!CURRENT_PATH:;=" "!") do (
            set "PART=%%~p"
            if /i "!PART!"=="!DIR_TO_ADD!" set "FOUND=1"
        )
        if "!FOUND!"=="1" (
            echo !DIR_TO_ADD! already in path
        ) else (
            echo Adding to path: !DIR_TO_ADD!
            if defined NEW_PATH (
                set "NEW_PATH=!NEW_PATH!;!DIR_TO_ADD!"
            ) else (
                set "NEW_PATH=!DIR_TO_ADD!"
            )
        )
    )

    rem Only update if path was changed; preserve the actual registry write result.
    if "!NEW_PATH!" neq "!CURRENT_PATH!" (
        reg add "%KEY_NAME%" /v "%VALUE_NAME%" /t REG_EXPAND_SZ /d "!NEW_PATH!" /f
        set "RESULT=!ERRORLEVEL!"
        if "!RESULT!"=="0" (
            echo Successfully added Apollo directories to PATH
        ) else (
            echo Failed to add Apollo directories to PATH
        )
    ) else (
        echo No changes needed to PATH
        set "RESULT=0"
    )
    exit /b !RESULT!
)

rem Check if removing from path
if /i "%~1"=="remove" (
    set "CHANGES_MADE=0"

    rem Process each directory to remove
    for /L %%i in (0,1,1) do (
        set "DIR_TO_REMOVE=!PATHS_TO_MANAGE[%%i]!"

        rem Remove only an exact PATH entry; leave similarly named folders intact.
        set "NEW_PATH="
        set "FOUND=0"
        for %%p in ("!CURRENT_PATH:;=" "!") do (
            set "PART=%%~p"
            if /i "!PART!"=="!DIR_TO_REMOVE!" (
                set "FOUND=1"
            ) else (
                if defined NEW_PATH (
                    set "NEW_PATH=!NEW_PATH!;!PART!"
                ) else (
                    set "NEW_PATH=!PART!"
                )
            )
        )
        if "!FOUND!"=="1" (
            echo Removing from path: !DIR_TO_REMOVE!
            set "CURRENT_PATH=!NEW_PATH!"
            set "CHANGES_MADE=1"
        ) else (
            echo !DIR_TO_REMOVE! not found in path
        )
    )

    rem Only update if path was changed
    if "!CHANGES_MADE!"=="1" (
        reg add "%KEY_NAME%" /v "%VALUE_NAME%" /t REG_EXPAND_SZ /d "!CURRENT_PATH!" /f
        set "RESULT=!ERRORLEVEL!"
        if "!RESULT!"=="0" (
            echo Successfully removed Apollo directories from PATH
        ) else (
            echo Failed to remove Apollo directories from PATH
        )
    ) else (
        echo No changes needed to PATH
        set "RESULT=0"
    )
    exit /b !RESULT!
)

echo Unknown parameter: %~1
echo Usage: %0 [add^|remove]
exit /b 1
