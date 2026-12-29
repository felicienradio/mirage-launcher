; SPDX-License-Identifier: GPL-3.0-or-later
; L'installateur de Mirage Launcher. Il installe le launcher pour l'utilisateur en cours, sans droits administrateur.
; Il ne contient aucun fichier du jeu. Compilé par installer/build.sh avec makensis -DVERSION=… -DEXE=…
Unicode true
!include "MUI2.nsh"
!define NAME "Mirage Launcher"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\MirageLauncher"
Name "${NAME}"
OutFile "Mirage-Launcher-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\Programs\Mirage Launcher"
InstallDirRegKey HKCU "${KEY}" "InstallLocation"
RequestExecutionLevel user
SetCompressor /SOLID lzma
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\mirage-launcher.exe"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "French"
!insertmacro MUI_LANGUAGE "English"
LangString NeedWebView ${LANG_FRENCH} "Mirage a besoin de « Microsoft Edge WebView2 Runtime », absent de ce PC. Installe-le depuis le site de Microsoft, puis ouvre Mirage."
LangString NeedWebView ${LANG_ENGLISH} "Mirage needs the Microsoft Edge WebView2 Runtime, which is missing on this PC. Install it from Microsoft's website, then open Mirage."

Section
  ; Mise à jour automatique (installateur lancé par Mirage avec /S) : on attend que Mirage soit fermé.
  IfSilent 0 ready
  StrCpy $1 0
  wait:
    IfFileExists "$INSTDIR\mirage-launcher.exe" 0 ready
    ClearErrors
    FileOpen $2 "$INSTDIR\mirage-launcher.exe" a
    IfErrors 0 free
    IntOp $1 $1 + 1
    IntCmp $1 60 ready
    Sleep 500
    Goto wait
  free:
    FileClose $2
  ready:
  SetOutPath "$INSTDIR"
  File "/oname=mirage-launcher.exe" "${EXE}"
!ifdef ENGINE
  ; Le moteur Mirage (Suspect Native modifié, GPL-3.0), que le launcher met en place au lancement du jeu.
  SetOutPath "$INSTDIR\moteur"
  File "/oname=mirage-native.exe" "${ENGINE}"
  SetOutPath "$INSTDIR"
!endif
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortcut "$SMPROGRAMS\${NAME}.lnk" "$INSTDIR\mirage-launcher.exe"
  CreateShortcut "$DESKTOP\${NAME}.lnk" "$INSTDIR\mirage-launcher.exe"
  WriteRegStr HKCU "${KEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${KEY}" "Publisher" "Mirage Launcher"
  WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\mirage-launcher.exe"
  WriteRegStr HKCU "${KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegDWORD HKCU "${KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
  ; WebView2 affiche l'interface : présent sur Windows 11, pas toujours sur Windows 10.
  ReadRegStr $0 HKLM "SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" "pv"
  StrCmp $0 "" 0 done
  ReadRegStr $0 HKCU "Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" "pv"
  StrCmp $0 "" 0 done
  MessageBox MB_OK|MB_ICONINFORMATION "$(NeedWebView)" /SD IDOK
  done:
  ; Après une mise à jour automatique, Mirage se rouvre.
  IfSilent 0 +2
  Exec '"$INSTDIR\mirage-launcher.exe"'
SectionEnd

; Les réglages, le moteur et les parties du joueur (%LOCALAPPDATA%\Mirage) restent en place.
Section "Uninstall"
  Delete "$INSTDIR\moteur\mirage-native.exe"
  RMDir "$INSTDIR\moteur"
  Delete "$INSTDIR\mirage-launcher.exe"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${NAME}.lnk"
  Delete "$DESKTOP\${NAME}.lnk"
  DeleteRegKey HKCU "${KEY}"
SectionEnd
