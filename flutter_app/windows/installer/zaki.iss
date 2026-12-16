; The Windows installer of the Flutter app (Inno Setup 6). Built on GitHub only (flutter.yml and flutter-release.yml, job `windows`):
;   ISCC.exe /DAppVersion=5.0.0 /DSourceDir=<build\windows\x64\runner\Release> /DOutDir=<where> zaki.iss
; It installs for the person only (no administrator, no machine-wide change), puts a Start-menu shortcut, and can be run silently by the app's own updater:
;   zaki-windows-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS
; No path, name or number of a person is in this file.
#ifndef AppVersion
  #error AppVersion must be given: /DAppVersion=5.0.0
#endif
#ifndef SourceDir
  #error SourceDir must be given: /DSourceDir=<the Release folder of the Flutter Windows build>
#endif
#ifndef AppBuild
  ; the build number stamped into the signed file: the program's updater reads it back, so an old signed installer cannot pass for a new one
  #define AppBuild "0"
#endif
#ifndef OutDir
  #define OutDir "."
#endif

[Setup]
; the same id in every version: a new one installs OVER the old one instead of beside it
AppId={{E09B9EEA-56A6-4465-9907-E4EB6D9FC64F}
AppName=Zaki Workspace Next
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersion}.{#AppBuild}
AppPublisher=Zaki
DefaultDirName={autopf}\Zaki Workspace Next
DefaultGroupName=Zaki Workspace Next
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=zaki-windows-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\zaki_workspace.exe
; the running app is closed for the update and opened again by the entry below
CloseApplications=yes
RestartApplications=no

[Tasks]
; the program stays by the clock and rings when a call comes, even with its window closed: for that it must be running, so it starts with Windows (no window, only the icon)
Name: "startup"; Description: "Start with Windows, so calls ring even when the window is closed"; GroupDescription: "Calls:"; Flags: checkedonce

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "ZakiWorkspaceNext"; ValueData: """{app}\zaki_workspace.exe"" --tray"; Flags: uninsdeletevalue; Tasks: startup

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Zaki Workspace Next"; Filename: "{app}\zaki_workspace.exe"

[Run]
; after a hand install: offer to open it; after a silent one (the updater): open it again
Filename: "{app}\zaki_workspace.exe"; Flags: nowait postinstall skipifsilent
; --tray: an update the person did not watch must not throw the window open for somebody who keeps the program by the clock
Filename: "{app}\zaki_workspace.exe"; Parameters: "--tray"; Flags: nowait runasoriginaluser; Check: WizardSilent

[Code]
// the program stays running after its window is closed, so the files are in use: it is ended before they are replaced (the update opens it again)
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM zaki_workspace.exe /F', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Result := '';
end;
