; No-Stick for Windows 11: the setup program. Built on a Windows PC with Inno Setup 6:
;   ISCC /DAppVersion=0.9.1 /DPayload=C:\path\to\no-stick-windows  windows\no-stick.iss
; windows/build-setup.sh gathers the payload on Linux (loader, theme, the installer scripts)
; and runs this on the Windows PC it is given. Bob does that from the recipe.
; For a test build the image can come from somewhere else:  No-Stick-Setup.exe /FROM=https://.../nostick-os.iso
#ifndef AppVersion
  #define AppVersion "0.0"
#endif
#ifndef Payload
  #define Payload "payload"
#endif

[Setup]
AppId={{B7E4C1A2-5D39-4F86-A0C7-2E9B6D3F8A14}
AppName=No-Stick
AppVersion={#AppVersion}
AppPublisher=Wallisoft
AppPublisherURL=https://no-stick.uk
DefaultDirName={autopf}\No-Stick
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
OutputDir=Output
OutputBaseFilename=No-Stick-Setup
SetupIconFile=no-stick.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=No-Stick boot menu
InfoBeforeFile=setup-before.txt

[Tasks]
Name: "desktopicon"; Description: "A No-Stick icon on the desktop"; Flags: unchecked
Name: "os"; Description: "Download nostick-os.iso live CD (recommended)"; GroupDescription: "No-Stick admin: the menu editor, and where you add and install systems. About 700 MB."

[Files]
Source: "{#Payload}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\No-Stick"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\nostick-console.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\no-stick.ico"; Comment: "No-Stick: restart into No-Stick admin, where the app is"
Name: "{autodesktop}\No-Stick"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\nostick-console.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\no-stick.ico"; Tasks: desktopicon

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\install-nostick.ps1"" uninstall"; Flags: waituntilterminated; RunOnceId: "NoStickMenuOut"

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
var
  TrialArmed: Boolean;

procedure CurStepChanged(CurStep: TSetupStep);
var
  rc: Integer;
  p, from: String;
begin
  if CurStep = ssPostInstall then begin
    p := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\setup-step.ps1') + '"';
    if WizardIsTaskSelected('os') then p := p + ' -Os';
    from := ExpandConstant('{param:FROM|}');
    if from <> '' then p := p + ' -From "' + from + '"';
    rc := 1;
    if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), p, '', SW_SHOW, ewWaitUntilTerminated, rc) then rc := 1;
    TrialArmed := (rc = 0);
    if rc = 1 then
      MsgBox('No-Stick''s menu was not set up on this PC, and nothing about how it starts was changed.' + #13#10 + #13#10 +
             'The reason is in C:\NoStick\setup.log.', mbInformation, MB_OK);
  end;
end;

function NeedRestart(): Boolean;
begin
  Result := TrialArmed;
end;
