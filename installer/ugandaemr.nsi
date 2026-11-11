Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"
!include "nsDialogs.nsh"
!include "FileFunc.nsh"

!ifndef APP_VERSION
  !define APP_VERSION "5.1.0"
!endif
!ifndef OUTPUT_FILE
  !define OUTPUT_FILE "UgandaEMR-${APP_VERSION}-Setup-x64.exe"
!endif
Name "UgandaEMR ${APP_VERSION}"
OutFile "${OUTPUT_FILE}"
InstallDir "$PROGRAMFILES64\UgandaEMR"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
SetCompressorDictSize 64
ShowInstDetails show
BrandingText "UgandaEMR offline setup"
!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_WELCOME
Page custom ModeCreate ModeLeave
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_LANGUAGE "English"

Var Mode
Var FreshRadio
Var UpgradeRadio
Var ExitCode
Var CmdLine

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "UgandaEMR ${APP_VERSION} requires 64-bit Windows."
    Abort
  ${EndIf}
  StrCpy $Mode "fresh"
  SetRegView 64
FunctionEnd

Function ModeCreate
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}
  ${NSD_CreateLabel} 0 0 100% 34u "Choose a deployment operation. Upgrades are limited to installations previously managed by this new installer. Legacy installations require a separately validated migration."
  Pop $0
  ${NSD_CreateRadioButton} 4u 48u 95% 14u "Fresh installation (new, isolated services and database)"
  Pop $FreshRadio
  ${NSD_CreateRadioButton} 4u 70u 95% 14u "Upgrade an existing managed UgandaEMR installation"
  Pop $UpgradeRadio
  ${If} $Mode == "upgrade"
    ${NSD_Check} $UpgradeRadio
  ${Else}
    ${NSD_Check} $FreshRadio
  ${EndIf}
  nsDialogs::Show
FunctionEnd

Function ModeLeave
  ${NSD_GetState} $UpgradeRadio $0
  ${If} $0 == ${BST_CHECKED}
    StrCpy $Mode "upgrade"
  ${Else}
    StrCpy $Mode "fresh"
  ${EndIf}
FunctionEnd

Section "Install UgandaEMR" SecMain
  SetOutPath "$INSTDIR\tools"
  File /r "..\scripts\*.ps1"
  SetOutPath "$INSTDIR\payload"
  File /r "..\payload\*.*"
  DetailPrint "Running $Mode workflow and preflight checks..."
  StrCpy $CmdLine '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\tools\Invoke-UgandaEMRSetup.ps1" -Mode "$Mode" -InstallRoot "$INSTDIR" -Version "${APP_VERSION}"'
  nsExec::ExecToLog $CmdLine
  Pop $ExitCode
  ${If} $ExitCode != 0
    DetailPrint "UgandaEMR setup failed. Exit code: $ExitCode"
    MessageBox MB_ICONSTOP "Installation did not complete. Review the setup log at $COMMONAPPDATA\UgandaEMR\logs. Existing clinical data has not been deliberately erased."
    Abort
  ${EndIf}
  WriteRegStr HKLM "Software\METS\UgandaEMR" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "Software\METS\UgandaEMR" "Version" "${APP_VERSION}"
SectionEnd
