; The installer for Windows, made by Inno Setup:
;
;     iscc /DVersion=0.0.1 /DApp=C:\...\.work\Slovo /O. app\bundle\installer.iss
;
; It installs for one person and needs no administrator. The models and past services are in another
; folder, %LOCALAPPDATA%\Slovo, and stay when Slovo is removed.

[Setup]
; Windows knows Slovo by this, so it must never change.
AppId={{6E0B6C5B-6B0E-4C55-9C0B-7B1C1E7E5A10}
AppName=Slovo
AppVersion={#Version}
AppVerName=Slovo {#Version}
AppPublisher=Slovo
DefaultDirName={localappdata}\Programs\Slovo
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile=AppIcon.ico
UninstallDisplayIcon={app}\bin\Slovo.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
OutputBaseFilename=Slovo-{#Version}-windows-x64

[InstallDelete]
; Nothing of an older version may stay beside the new one.
Type: filesandordirs; Name: "{app}\bin"
Type: filesandordirs; Name: "{app}\Helpers"
Type: filesandordirs; Name: "{app}\Resources"

[Files]
Source: "{#App}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Slovo"; Filename: "{app}\bin\Slovo.exe"
; Not again after someone deleted it.
Name: "{autodesktop}\Slovo"; Filename: "{app}\bin\Slovo.exe"; Check: not IsUpdate

[Run]
Filename: "{app}\bin\Slovo.exe"; Description: "Open Slovo"; Flags: nowait postinstall skipifsilent
Filename: "{app}\bin\Slovo.exe"; Flags: nowait; Check: Reopens

[Code]
{ Slovo itself started this and closed. See app/updates.blood. }
function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:update|no}') <> 'no';
end;

{ It closed only to become new, not because someone was done with it. }
function Reopens: Boolean;
begin
  Result := ExpandConstant('{param:update|no}') = 'yes';
end;
