[Setup]
AppId={{8B84185A-6170-4E87-8A89-9A3311394B73}
AppName=StampDesk
AppVersion=1.0.0
AppPublisher=StampDesk
AppPublisherURL=https://stampdesk.com/
AppSupportURL=https://stampdesk.com/
AppUpdatesURL=https://stampdesk.com/
DefaultDirName={autopf}\StampDesk
ChangesAssociations=yes
DisableProgramGroupPage=yes
OutputBaseFilename=StampDesk_Setup
Compression=lzma
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\stampdesk.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; NOTE: Don't use "Flags: ignoreversion" on any shared system files

[Icons]
Name: "{autoprograms}\StampDesk"; Filename: "{app}\stampdesk.exe"
Name: "{autodesktop}\StampDesk"; Filename: "{app}\stampdesk.exe"; Tasks: desktopicon

[Registry]
; PDF File Association
Root: HKCR; Subkey: ".pdf"; ValueType: string; ValueName: ""; ValueData: "StampDeskPDF"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".pdf\OpenWithProgids"; ValueType: string; ValueName: "StampDeskPDF"; ValueData: ""; Flags: uninsdeletevalue
Root: HKCR; Subkey: "StampDeskPDF"; ValueType: string; ValueName: ""; ValueData: "PDF Document"; Flags: uninsdeletekey
Root: HKCR; Subkey: "StampDeskPDF\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\stampdesk.exe,0"
Root: HKCR; Subkey: "StampDeskPDF\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\stampdesk.exe"" ""%1"""

; DOCX File Association
Root: HKCR; Subkey: ".docx"; ValueType: string; ValueName: ""; ValueData: "StampDeskDOCX"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".docx\OpenWithProgids"; ValueType: string; ValueName: "StampDeskDOCX"; ValueData: ""; Flags: uninsdeletevalue
Root: HKCR; Subkey: "StampDeskDOCX"; ValueType: string; ValueName: ""; ValueData: "DOCX Document"; Flags: uninsdeletekey
Root: HKCR; Subkey: "StampDeskDOCX\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\stampdesk.exe,0"
Root: HKCR; Subkey: "StampDeskDOCX\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\stampdesk.exe"" ""%1"""

; PNG File Association
Root: HKCR; Subkey: ".png"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".png\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; JPG File Association
Root: HKCR; Subkey: ".jpg"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".jpg\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; JPEG File Association
Root: HKCR; Subkey: ".jpeg"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".jpeg\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; WEBP File Association
Root: HKCR; Subkey: ".webp"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".webp\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; BMP File Association
Root: HKCR; Subkey: ".bmp"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".bmp\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; GIF File Association
Root: HKCR; Subkey: ".gif"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".gif\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; TIFF File Association
Root: HKCR; Subkey: ".tiff"; ValueType: string; ValueName: ""; ValueData: "StampDeskImage"; Flags: uninsdeletevalue
Root: HKCR; Subkey: ".tiff\OpenWithProgids"; ValueType: string; ValueName: "StampDeskImage"; ValueData: ""; Flags: uninsdeletevalue

; Shared Image Association Data
Root: HKCR; Subkey: "StampDeskImage"; ValueType: string; ValueName: ""; ValueData: "Image File"; Flags: uninsdeletekey
Root: HKCR; Subkey: "StampDeskImage\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\stampdesk.exe,0"
Root: HKCR; Subkey: "StampDeskImage\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\stampdesk.exe"" ""%1"""

[Run]
Filename: "{app}\stampdesk.exe"; Description: "{cm:LaunchProgram,StampDesk}"; Flags: nowait postinstall skipifsilent
