# NSIS Packaging
# see options at: https://cmake.org/cmake/help/latest/cpack_gen/nsis.html

set(CPACK_NSIS_INSTALLED_ICON_NAME "${PROJECT__DIR}\\\\${PROJECT_EXE}")

# Extra install commands
# Restores permissions on the install directory
# Migrates config files from the root into the new config folder
# Install service
SET(CPACK_NSIS_EXTRA_INSTALL_COMMANDS
        "${CPACK_NSIS_EXTRA_INSTALL_COMMANDS}
        IfSilent +2 0
        # ExecShell 'open' 'https://docs.lizardbyte.dev/projects/sunshine'
        nsExec::ExecToLog 'icacls \\\"$INSTDIR\\\" /reset'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\update-path.bat\\\" add'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\drivers\\\\sudovda\\\\install.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\migrate-config.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\add-firewall-rule.bat\\\"'
        nsExec::ExecToLog \
          'powershell.exe -NoProfile -ExecutionPolicy Bypass -File \\\"$INSTDIR\\\\scripts\\\\install-gamepad.ps1\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\install-service.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\autostart-service.bat\\\"'
        # Migrate files bundled by older Apollo releases without touching a separately installed Zako package or its driver.
        IfFileExists \\\"$INSTDIR\\\\uninstall-zako.exe\\\" ApolloLegacyZakoFilesDone
        Delete \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\install-vmouse.bat\\\"
        Delete \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\uninstall-vmouse.bat\\\"
        RMDir /r \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\driver\\\"
        RMDir \\\"$INSTDIR\\\\scripts\\\\vmouse\\\"
        Delete \\\"$INSTDIR\\\\tools\\\\nefconw.exe\\\"
        RMDir /r \\\"$INSTDIR\\\\tools\\\\vmouse\\\"
        ApolloLegacyZakoFilesDone:
        NoController:
        ")

# Extra uninstall commands
# Uninstall service
set(CPACK_NSIS_EXTRA_UNINSTALL_COMMANDS
        "${CPACK_NSIS_EXTRA_UNINSTALL_COMMANDS}
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\delete-firewall-rule.bat\\\"'
        # Remove Zako before deleting ApolloService; its script may stop/restart the service.
        # Abort Apollo uninstall if driver cleanup fails, preserving the retry tools.
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\apollo\\\\uninstall-zako.bat\\\"'
        Pop $0
        StrCmp $0 0 ZakoCleanupDone
        MessageBox MB_ICONSTOP 'Zako driver cleanup failed (exit code $0). Apollo uninstall has been stopped so cleanup can be retried.'
        Abort
        ZakoCleanupDone:
        Delete \\\"$INSTDIR\\\\scripts\\\\apollo\\\\uninstall-zako.bat\\\"
        RMDir \\\"$INSTDIR\\\\scripts\\\\apollo\\\"
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\uninstall-service.bat\\\"'
        Delete \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\install-vmouse.bat\\\"
        Delete \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\uninstall-vmouse.bat\\\"
        RMDir /r \\\"$INSTDIR\\\\scripts\\\\vmouse\\\\driver\\\"
        RMDir \\\"$INSTDIR\\\\scripts\\\\vmouse\\\"
        Delete \\\"$INSTDIR\\\\tools\\\\nefconw.exe\\\"
        Delete \\\"$INSTDIR\\\\uninstall-zako.exe\\\"
        DeleteRegKey HKLM Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\ZakoVirtualMouse
        nsExec::ExecToLog '\\\"$INSTDIR\\\\sunshine.exe\\\" --restore-nvprefs-undo'
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove Virtual Gamepad?' \
            /SD IDNO IDNO NoGamepad
            nsExec::ExecToLog \
              'powershell.exe -NoProfile -ExecutionPolicy Bypass -File \
                \\\"$INSTDIR\\\\scripts\\\\uninstall-gamepad.ps1\\\"'; \
              skipped if no
        NoGamepad:
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove SudoVDA Virtual Display Driver?' \
            /SD IDNO IDNO NoSudoVDA
            nsExec::ExecToLog '\\\"$INSTDIR\\\\drivers\\\\sudovda\\\\uninstall.bat\\\"'; skipped if no
        NoSudoVDA:
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove $INSTDIR (this includes the configuration, cover images, and settings)?' \
            /SD IDNO IDNO NoDelete
            RMDir /r \\\"$INSTDIR\\\"; skipped if no
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\update-path.bat\\\" remove'
        NoDelete:
        ")

# Adding an option for the start menu
set(CPACK_NSIS_MODIFY_PATH OFF)
set(CPACK_NSIS_EXECUTABLES_DIRECTORY ".")
# This will be shown on the installed apps Windows settings
set(CPACK_NSIS_INSTALLED_ICON_NAME "sunshine.exe")
set(CPACK_NSIS_CREATE_ICONS_EXTRA
        "${CPACK_NSIS_CREATE_ICONS_EXTRA}
        SetOutPath '\$INSTDIR'
        CreateShortCut '\$SMPROGRAMS\\\\$STARTMENU_FOLDER\\\\${CMAKE_PROJECT_NAME}.lnk' \
            '\$INSTDIR\\\\sunshine.exe' '--shortcut'
        ")
set(CPACK_NSIS_DELETE_ICONS_EXTRA
        "${CPACK_NSIS_DELETE_ICONS_EXTRA}
        Delete '\$SMPROGRAMS\\\\$MUI_TEMP\\\\${CMAKE_PROJECT_NAME}.lnk'
        ")

# Checking for previous installed versions
# Upgrade in place: do not uninstall the previous Apollo installation first.
# This prevents an Apollo update from removing separately managed Zako components.
set(CPACK_NSIS_ENABLE_UNINSTALL_BEFORE_INSTALL "OFF")

# set(CPACK_NSIS_HELP_LINK "https://docs.lizardbyte.dev/projects/sunshine/latest/md_docs_2getting__started.html")
# set(CPACK_NSIS_URL_INFO_ABOUT "${CMAKE_PROJECT_HOMEPAGE_URL}")
# set(CPACK_NSIS_CONTACT "${CMAKE_PROJECT_HOMEPAGE_URL}/support")

# set(CPACK_NSIS_MENU_LINKS
#         "https://docs.lizardbyte.dev/projects/sunshine" "Sunshine documentation"
#         "https://app.lizardbyte.dev" "LizardByte Web Site"
#         "https://app.lizardbyte.dev/support" "LizardByte Support")
set(CPACK_NSIS_MANIFEST_DPI_AWARE true)
