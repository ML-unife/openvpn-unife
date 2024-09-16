##
##  Basic OpenVPN installation and configuration wrapper
##
##  It will download a hash from the web server containing a MD5 hash of the current install wrapper.
##  If the downloaded hash do not match the calculated hash for the installer, the installer aborts
##  immediately.
##
##  Then OpenVPN is downloaded, together with a new MD5 hash of that package.  This hash is again
##  validated against the downloaded OpenVPN installer, before the OpenVPN installer is started.
##
##  The user is then asked for a ZIP file, containing certificate and configuration files.
##  This file is then unpacked in the Program Files\OpenVPN\config directory.
##
##  The uninstall section will empty all config files and .p12 certificates from the
##  Program Files\OpenVPN\config directory, before starting the OpenVPN uninstaller.
##
##  GPLv2 only - Copyright (C) 2010
##               David Sommerseth <dazo@users.sourceforge.net>
##
##  This program is free software; you can redistribute it and/or
##  modify it under the terms of the GNU General Public License
##  as published by the Free Software Foundation; version 2
##  of the License.
##
##  This program is distributed in the hope that it will be useful,
##  but WITHOUT ANY WARRANTY; without even the implied warranty of
##  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
##  GNU General Public License for more details.
##
##  You should have received a copy of the GNU General Public License
##  along with this program; if not, write to the Free Software
##  Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
## 
##
## NOTE IMPORTANTI:
##    Dopo le modifiche, cambiare:
##    - OutFile "openvpn-unife_X.Y.exe"
##    - ...."OpenVPN Installation and configuration wizard X.Y"
##
##
## CRONOLOGIA
##
##
## v4.12
##   ignore-unknown-option register-dns
##   setenv CLIENT_CERT 0
##   setenv FRIENDLY_NAME
##
## v4.11
##   Aggiornamento rotte Cineca per telelavoro
##
## v4.10
##   Aggiornamento configurazioni ovpn:
##    + remote-cert-tls server
##    + ignore-unknown-option block-outside-dns
##    + rotte verso Cineca e INFN (Docenti e PTA) e INFN (studenti)
##
## v4.9
##   Modificati URL: da http a https
##
## v4.8
##   Nuovo installer di openvpn.net di tipo MSI 
##   Download differenziato per versioni 32bit / 64bit / arm64
##   Pulizia script (eliminate parti inutili)
##   Forza ri installazione se openvpn già presente
##   Uninstall rimuove le chiavi di registro per openvpn-unife e cancella
##   le configurazioni, non rimuove openvpn
##
## v4.7
##   Modificati URL: sul portale è stato sostituito "x-te" con "studiare"
##
## v4.6
##   Aggiunta configurazione "PTA telelavoro.ovpn"
##   USATO NSIS 3.04
##
## v4.0
##   Nuova ca.crt
## 
## v3.5
##   Corretto nome del file da scaricare ("openvpn-installer-i686.exe")
##
## v3.4
##   Scarica openvpn-i686 o openvpn-x86_64 a seconda del sistema operativo


!define VERSION 4.12
!define /date MYTIMESTAMP "%Y%m%d%H%M%S"

Name "OpenVPN: installazione guidata"
OutFile "openvpn-unife_${VERSION}.${MYTIMESTAMP}_biblioteche.exe"
LoadLanguageFile "${NSISDIR}\Contrib\Language files\Italian.nlf"

!AddPluginDir ./plugins
!include nsDialogs.nsh
!include LogicLib.nsh
!include x64.nsh
!include WinVer.nsh
# LoadLanguageFile "/usr/share/nsis/Contrib/Language files/<YourLanguage>.nlf"

# The default installation directory - will be modified later on
InstallDir $TEMP

# Request application privileges for Windows Vista - required by OpenVPN installer too.
RequestExecutionLevel admin
XPStyle on


#
# Pages
#
Page components
Page instfiles
Page custom CertInstall
UninstPage instfiles


#
# Misc variables used by the functions and sections
#
Var fnc_OVPNabort
Var Dialog
Var URL_OpenVPNinstaller
Var ProgramFilePath

#
# codice ripetuto in .oninit e un.oninit (installazione e disinstallazione)
#
!macro Inizializza

  # determina percorso "Program Files" a seconda che sia un sistema 32 o 64bit
  # determina URL del portale da cui scaricare openvpn (versione 32 o 64bit)
  ${If} ${RunningX64}
    StrCpy $ProgramFilePath           $PROGRAMFILES64
	StrCpy $URL_OpenVPNinstaller     "https://www.unife.it/it/studiare/servizi-online/vpn/file/openvpn-installer-x86-64.msi"
  ${Else}
    StrCpy $ProgramFilePath           $PROGRAMFILES
	StrCpy $URL_OpenVPNinstaller     "https://www.unife.it/it/studiare/servizi-online/vpn/file/openvpn-installer-x86-32.msi"
  ${EndIf}
  
  # reimposta URL se sistema ARM
  ${If} ${IsNativeARM64}
    StrCpy $URL_OpenVPNinstaller     "https://www.unife.it/it/studiare/servizi-online/vpn/file/openvpn-installer-arm64.msi"
  ${EndIf}

!macroend

#
# preinstallazione : inizializza variabili e controlla sia almenno win7
#
Function .onInit
  
  # esci se sistema troppo vecchio (almeno win7)
  ${IfNot} ${AtLeastWin7}
    MessageBox MB_OK|MB_ICONEXCLAMATION "Impossibile installare. Occorre almeno Windows 7."
	Abort
  ${EndIf}
  
  !insertmacro Inizializza
  
FunctionEnd

#
# predisinstallazione: inizializza variabili
#
Function un.onInit
  
  !insertmacro Inizializza
  
FunctionEnd

#
# Download and install OpenVPN
#
Function OVPNabort
   MessageBox MB_OK|MB_ICONSTOP "Installazione di OpenVPN fallita."
   Abort
FunctionEnd


Section "OpenVPN - download e installazione"
  AddSize 4000
  SetOutPath $TEMP
  GetFunctionAddress $fnc_OVPNabort OVPNabort

  DetailPrint "Download di OpenVPN da $URL_OpenVPNinstaller"
  inetc::get /TRANSLATE "Downloading: %s " "Connecting ... " s m t "" " %dkiB (%d%%) of %dkiB. (Speed: %d.%02dkiB/s) " "" $URL_OpenVPNinstaller openvpn-install.msi /END

  Pop $0
  DetailPrint "Result: $0"
  StrCmp $0 "OK" 0 $fnc_OVPNabort

  # Tenta l'intallazione
  # Potrebbe fallire se openvpn già installato:
  # in alcuni casi ri-installa correttamente, in altri segnala errore 1603
  # non chiaro da cosa dipenda
  DetailPrint "Installazione OpenVPN"
  ExecWait 'msiexec /i "openvpn-install.msi" /passive' $1
  DetailPrint "Esito installazione: $1"
  
  # Installazione fallisce perchè già installato? si > continua;  no > termina
  StrCmp $1 "1603" 0 termina
  DetailPrint "Forza reinstallazione OpenVPN"
  ExecWait 'msiexec /fa "openvpn-install.msi" /passive' $1
      
termina:
  
  Delete openvpn-install.msi
  StrCmp $1 "0" 0 $fnc_OVPNabort
SectionEnd


Function certinst_noBack
   Abort
FunctionEnd

Function CertInstall
   # Cancello i vecchi file di configurazione
   Delete "$ProgramFilePath\OpenVPN\config\Docenti e PTA.ovpn"
   Delete "$ProgramFilePath\OpenVPN\config\Studenti.ovpn"
   Delete "$ProgramFilePath\OpenVPN\config\PTA Telelavoro\PTA Telelavoro.ovpn"
   
   !define CONFFILE1 "Docenti e PTA - biblioteche.ovpn"
   !define CONFFILE2 "Studenti - biblioteche.ovpn"

   SetOutPath $ProgramFilePath\OpenVPN\config
   File "${CONFFILE1}"
   File "${CONFFILE2}"

   nsDialogs::Create 1018
   Pop $Dialog
   ${If} $Dialog == error
        Abort
   ${EndIf}

   ${NSD_OnBack} certinst_noBack

   ${NSD_CreateLabel} 0 30 100% 80% "Installazione completata. Avviare il programma usando l'icona 'OpenVPN GUI' sul desktop"
   WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\openvpn-unife" "DisplayName" "OpenVPN configuration for UniFe ${VERSION}"
   WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\openvpn-unife" "UninstallString" "$ProgramFilePath\OpenVPN\uninst-openvpn-unife.exe"
   WriteUninstaller "$ProgramFilePath\OpenVPN\uninst-openvpn-unife.exe"
   nsDialogs::Show
FunctionEnd



#
# UNINSTALL
#
Section "Uninstall"
  Delete $ProgramFilePath\OpenVPN\uninst-openvpn-unife.exe
  Delete "$ProgramFilePath\OpenVPN\config\Docenti e PTA - biblioteche.ovpn"
  Delete "$ProgramFilePath\OpenVPN\config\Docenti e PTA - telelavoro.ovpn"
  Delete "$ProgramFilePath\OpenVPN\config\Studenti - biblioteche.ovpn"
  Delete "$ProgramFilePath\OpenVPN\config\Studenti - laboratori.ovpn"
  #ExecWait '"$ProgramFilePath\OpenVPN\Uninstall.exe"'
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\openvpn-unife"
SectionEnd
