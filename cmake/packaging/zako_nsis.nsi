Unicode true
RequestExecutionLevel admin
Name "Zako Virtual Mouse"
OutFile "Zako-Virtual-Mouse-Setup.exe"
InstallDir "$PROGRAMFILES64\Apollo"
ShowInstDetails show
ShowUninstDetails show


Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "Install Zako Virtual Mouse"
  ; Validate only when installation starts. NSIS calls .onVerifyInstDir
  ; while browsing too, which prevents users from navigating to Apollo on D:.
  IfFileExists "$INSTDIR\\sunshine.exe" apollo_directory_valid
  MessageBox MB_ICONSTOP "Select the folder where Apollo is installed (sunshine.exe must be present)."
  Abort
  apollo_directory_valid:
  SetOutPath "$INSTDIR\scripts\vmouse"
  File /r "${ZAKO_STAGE}\scripts\vmouse\*"
  SetOutPath "$INSTDIR\tools"
  File "${ZAKO_STAGE}\tools\nefconw.exe"

  WriteUninstaller "$INSTDIR\uninstall-zako.exe"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse" "DisplayName" "Zako Virtual Mouse"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse" "UninstallString" '"$INSTDIR\uninstall-zako.exe"'
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse" "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse" "NoRepair" 1

  DetailPrint "Installing/updating only the Zako driver. Apollo application files are not changed."
  ExecWait '"$SYSDIR\cmd.exe" /c ""$INSTDIR\scripts\vmouse\install-vmouse.bat""' $0
  IntCmp $0 0 zako_install_success zako_install_failure zako_install_failure
  zako_install_failure:
    MessageBox MB_ICONSTOP "Zako driver installation failed (exit code $0). Apollo has not been modified. See the installation details."
    Abort
  zako_install_success:
SectionEnd

Section "Uninstall"
  IfFileExists "$INSTDIR\scripts\vmouse\uninstall-vmouse.bat" zako_uninstall_script_found zako_uninstall_script_missing
  zako_uninstall_script_found:
    DetailPrint "Removing Zako device and driver package..."
    ExecWait '"$SYSDIR\cmd.exe" /c ""$INSTDIR\scripts\vmouse\uninstall-vmouse.bat""' $0
    IntCmp $0 0 zako_uninstall_success zako_uninstall_failure zako_uninstall_failure
  zako_uninstall_failure:
    MessageBox MB_ICONSTOP "Zako driver removal failed (exit code $0). Files have been kept so cleanup can be retried."
    Abort
  zako_uninstall_script_missing:
    MessageBox MB_ICONSTOP "Zako uninstaller script is missing. No Zako files were removed."
    Abort
  zako_uninstall_success:
  Delete "$INSTDIR\scripts\vmouse\install-vmouse.bat"
  Delete "$INSTDIR\scripts\vmouse\uninstall-vmouse.bat"
  RMDir /r "$INSTDIR\scripts\vmouse\driver"
  RMDir "$INSTDIR\scripts\vmouse"
  Delete "$INSTDIR\tools\nefconw.exe"
  Delete "$INSTDIR\uninstall-zako.exe"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\ZakoVirtualMouse"
SectionEnd
