# NSIS Packaging
# see options at: https://cmake.org/cmake/help/latest/cpack_gen/nsis.html

set(CPACK_NSIS_INSTALLED_ICON_NAME "${PROJECT__DIR}\\\\${PROJECT_EXE}")

# Extra install commands
# Restores permissions on the install directory
# Migrates config files from the root into the new config folder
# Install service
SET(CPACK_NSIS_EXTRA_INSTALL_COMMANDS
        "${CPACK_NSIS_EXTRA_INSTALL_COMMANDS}
        IfSilent PathSetupDone 0
        # ExecShell 'open' 'https://docs.lizardbyte.dev/projects/sunshine'
        nsExec::ExecToLog 'icacls \\\"$INSTDIR\\\" /reset'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\update-path.bat\\\" add'
        Pop $1
        StrCmp $1 0 PathAddDone
        MessageBox MB_OK|MB_ICONEXCLAMATION 'Apollo could not add its directories to the system PATH. The application can still run, but some integrations may need manual PATH setup.' /SD IDOK
        PathAddDone:
        PathSetupDone:
        nsExec::ExecToLog '\\\"$INSTDIR\\\\drivers\\\\sudovda\\\\install.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\migrate-config.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\add-firewall-rule.bat\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\vmouse\\\\stage-vmouse-payload.bat\\\"'
        Pop $1
        StrCmp $1 0 VmousePayloadReady
        MessageBox MB_OK|MB_ICONEXCLAMATION 'Apollo could not pre-stage the optional Zako Virtual Mouse payload. Apollo will still be installed; install Zako later from the Inputs settings after resolving the payload issue.' /SD IDOK
        DetailPrint 'Optional Zako payload staging failed; continuing with Apollo installation.'
        VmousePayloadReady:
        nsExec::ExecToLog \
          'powershell.exe -NoProfile -ExecutionPolicy Bypass -File \\\"$INSTDIR\\\\scripts\\\\install-gamepad.ps1\\\"'
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\install-service.bat\\\"'
        Pop $1
        StrCmp $1 0 ApolloServiceInstalled
        MessageBox MB_OK|MB_ICONSTOP 'Apollo could not install and start its Windows service. The installation will stop rather than leave a partially configured host.' 
        Abort
        ApolloServiceInstalled:
        IfFileExists '$INSTDIR/scripts/autostart-service.bat' 0 NoAutoStart
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\autostart-service.bat\\\"'
        Pop $1
        StrCmp $1 0 AutoStartConfigured
        MessageBox MB_OK|MB_ICONSTOP 'Apollo could not enable or start its automatic service startup option. The installation will stop rather than report a configuration that was not applied.'
        Abort
        AutoStartConfigured:
        NoAutoStart:
        NoController:
        ")

# Extra uninstall commands
# The signed Zako payload lives under ProgramData, outside CPack's install manifest.
set(CPACK_NSIS_EXTRA_UNINSTALL_COMMANDS
        "${CPACK_NSIS_EXTRA_UNINSTALL_COMMANDS}
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\delete-firewall-rule.bat\\\"'
        MessageBox MB_YESNO|MB_ICONQUESTION 'Do you want to remove the Zako Virtual Mouse driver?' /SD IDNO IDNO KeepZako
            nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\vmouse\\\\run-vmouse-uninstall.bat\\\"'
            Pop $1
            StrCmp $1 0 ZakoChoiceDone
            MessageBox MB_OK|MB_ICONEXCLAMATION 'Zako driver cleanup could not complete safely. Another Zako task may still be active, or driver cleanup failed. Apollo and its service will be left installed; wait for the task to finish and retry.' /SD IDOK
            Abort
        KeepZako:
            DetailPrint 'Keeping the Zako Virtual Mouse driver and its ProgramData payload.'
        ZakoChoiceDone:
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\uninstall-service.bat\\\"'
        Pop $1
        StrCmp $1 0 ApolloServiceRemoved
        MessageBox MB_OK|MB_ICONSTOP 'Apollo could not safely stop and remove its Windows service. The uninstallation will stop here so Windows does not retain a service pointing to files that are about to be deleted. Resolve the service issue and retry.' /SD IDOK
        Abort
        ApolloServiceRemoved:
        nsExec::ExecToLog '\\\"$INSTDIR\\\\sunshine.exe\\\" --restore-nvprefs-undo'
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove Virtual Gamepad?' \
            /SD IDNO IDNO NoGamepad
            nsExec::ExecToLog \
              'powershell.exe -NoProfile -ExecutionPolicy Bypass -File \
                \\\"$INSTDIR\\\\scripts\\\\uninstall-gamepad.ps1\\\"'
        NoGamepad:
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove SudoVDA Virtual Display Driver?' \
            /SD IDNO IDNO NoSudoVDA
            nsExec::ExecToLog '\\\"$INSTDIR\\\\drivers\\\\sudovda\\\\uninstall.bat\\\"'
        NoSudoVDA:
        nsExec::ExecToLog '\\\"$INSTDIR\\\\scripts\\\\update-path.bat\\\" remove'
        Pop $1
        StrCmp $1 0 PathCleanupDone
        MessageBox MB_OK|MB_ICONEXCLAMATION 'Apollo could not fully remove its entries from the system PATH. You may need to remove stale Apollo PATH entries manually.' /SD IDOK
        PathCleanupDone:
        MessageBox MB_YESNO|MB_ICONQUESTION \
            'Do you want to remove $INSTDIR (this includes the configuration, cover images, and settings)?' \
            /SD IDNO IDNO NoDelete
            RMDir /r \\\"$INSTDIR\\\"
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
set(CPACK_NSIS_ENABLE_UNINSTALL_BEFORE_INSTALL "ON")

# set(CPACK_NSIS_HELP_LINK "https://docs.lizardbyte.dev/projects/sunshine/latest/md_docs_2getting__started.html")
# set(CPACK_NSIS_URL_INFO_ABOUT "${CMAKE_PROJECT_HOMEPAGE_URL}")
# set(CPACK_NSIS_CONTACT "${CMAKE_PROJECT_HOMEPAGE_URL}/support")

# set(CPACK_NSIS_MENU_LINKS
#         "https://docs.lizardbyte.dev/projects/sunshine" "Sunshine documentation"
#         "https://app.lizardbyte.dev" "LizardByte Web Site"
#         "https://app.lizardbyte.dev/support" "LizardByte Support")
set(CPACK_NSIS_MANIFEST_DPI_AWARE true)
