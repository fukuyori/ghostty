; Inno Setup script for the Ghostty Windows installer.
;
; Compile through scripts/build-installer.ps1, which supplies every define
; below from the release tree and optionally configures Authenticode signing.
; Requires Inno Setup 6.3 or newer (x64compatible architecture names).
;
; Defines:
;   GhosttyVersion         Semantic version string, e.g. 1.3.2-windows.1
;   GhosttyNumericVersion  Four-part numeric version, e.g. 1.3.2.1
;   GhosttySourceDir       Release prefix that contains bin\ and share\
;   GhosttyOutputDir       Directory that receives the installer
;   GhosttyOutputBase      Installer file name without extension
;   GhosttyAppName         Product name shown to people (brand.display_name)
;   GhosttyExeName         Executable name without .exe (brand.exe_name)
;   GhosttyResourcesDir    Directory under share\ (brand.resources_dir_name)
;   GhosttyAppId           Installer AppId GUID without braces
;                          (brand.windows.installer_app_id)
;   GhosttyAppUserModelId  Toast notification AUMID
;                          (brand.windows.app_user_model_id)
;   GhosttySign            Defined when the installer and uninstaller are
;                          signed with the "ghosttysign" sign tool that the
;                          build script registers on the ISCC command line.

#ifndef GhosttyVersion
  #error GhosttyVersion must be defined (use scripts/build-installer.ps1)
#endif
#ifndef GhosttyNumericVersion
  #error GhosttyNumericVersion must be defined
#endif
#ifndef GhosttySourceDir
  #error GhosttySourceDir must be defined
#endif
#ifndef GhosttyAppName
  #error GhosttyAppName must be defined
#endif
#ifndef GhosttyExeName
  #error GhosttyExeName must be defined
#endif
#ifndef GhosttyResourcesDir
  #error GhosttyResourcesDir must be defined
#endif
#ifndef GhosttyAppId
  #error GhosttyAppId must be defined
#endif
#ifndef GhosttyAppUserModelId
  #error GhosttyAppUserModelId must be defined
#endif
#ifndef GhosttyOutputDir
  #define GhosttyOutputDir "..\..\zig-out\installer"
#endif
#ifndef GhosttyOutputBase
  #define GhosttyOutputBase GhosttyExeName + "-" + GhosttyVersion + "-x64-setup"
#endif

[Setup]
; Keep this GUID stable across releases so upgrades replace the previous
; installation instead of creating a second entry.
AppId={{{#GhosttyAppId}}
AppName={#GhosttyAppName}
AppVersion={#GhosttyVersion}
AppVerName={#GhosttyAppName} {#GhosttyVersion}
AppPublisher=fukuyori
AppPublisherURL=https://github.com/fukuyori/ghostty
AppSupportURL=https://github.com/fukuyori/ghostty/issues
AppUpdatesURL=https://github.com/fukuyori/ghostty/releases
VersionInfoVersion={#GhosttyNumericVersion}
VersionInfoTextVersion={#GhosttyVersion}
VersionInfoProductTextVersion={#GhosttyVersion}
VersionInfoDescription={#GhosttyAppName} terminal emulator setup
VersionInfoProductName={#GhosttyAppName}
DefaultDirName={autopf}\{#GhosttyAppName}
DefaultGroupName={#GhosttyAppName}
DisableProgramGroupPage=yes
UninstallDisplayName={#GhosttyAppName}
UninstallDisplayIcon={app}\bin\{#GhosttyExeName}.exe
LicenseFile=..\..\LICENSE
SetupIconFile=ghostty.ico
; The terminal is x64 only. x64compatible also covers Arm64 hosts that run
; x64 binaries through emulation.
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Per-user installs need no elevation; the dialog lets the user pick
; a machine-wide install under Program Files instead.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Windows 10 1809 is the oldest release with the DirectComposition and
; Per-Monitor V2 behaviour the Win32 app runtime relies on.
MinVersion=10.0.17763
OutputDir={#GhosttyOutputDir}
OutputBaseFilename={#GhosttyOutputBase}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ChangesEnvironment=yes
CloseApplications=yes
RestartApplications=no
#ifdef GhosttySign
SignTool=ghosttysign
SignedUninstaller=yes
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "japanese"; MessagesFile: "compiler:Languages\Japanese.isl"

[CustomMessages]
english.AddToPath=Add {#GhosttyAppName} to the PATH environment variable
english.EnvironmentGroup=Environment:
japanese.AddToPath=環境変数 PATH に {#GhosttyAppName} を追加する
japanese.EnvironmentGroup=環境:

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "addtopath"; Description: "{cm:AddToPath}"; GroupDescription: "{cm:EnvironmentGroup}"; Flags: unchecked

[Files]
; The layout must stay bin\ + share\ because the executable locates its
; resources by climbing from its own path until share\terminfo\ghostty.terminfo
; is found; share\ghostty next to it then becomes the resources directory.
Source: "{#GhosttySourceDir}\bin\{#GhosttyExeName}.exe"; DestDir: "{app}\bin"; Flags: ignoreversion
; The ConPTY host, next to the executable so Ghostty loads it in preference
; to the one in kernel32. That one drops APC, which hides every image a
; program draws with the Kitty graphics protocol. Both files are required
; and must be the matched pair: conpty.dll on its own silently falls back
; to the in-box host, which looks like no change rather than an error.
Source: "{#GhosttySourceDir}\bin\conpty.dll"; DestDir: "{app}\bin"; Flags: ignoreversion
Source: "{#GhosttySourceDir}\bin\OpenConsole.exe"; DestDir: "{app}\bin"; Flags: ignoreversion
; Required by the MIT license the ConPTY host is redistributed under.
Source: "..\..\dist\windows\THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
; The whole terminfo directory, so the compiled database ships alongside the
; source. Without it, programs that read terminfo inside Ghostty fail with
; 'xterm-ghostty': unknown terminal type.
Source: "{#GhosttySourceDir}\share\terminfo\*"; DestDir: "{app}\share\terminfo"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#GhosttySourceDir}\share\{#GhosttyResourcesDir}\*"; DestDir: "{app}\share\{#GhosttyResourcesDir}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#GhosttyAppName}"; Filename: "{app}\bin\{#GhosttyExeName}.exe"; WorkingDir: "{userdocs}"
Name: "{group}\Uninstall {#GhosttyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#GhosttyAppName}"; Filename: "{app}\bin\{#GhosttyExeName}.exe"; WorkingDir: "{userdocs}"; Tasks: desktopicon

[Registry]
; Ghostty registers this AppUserModelID for toast notifications when it first
; shows one, and Windows then keeps per-app notification settings under it.
; Neither is created here; both are removed for the uninstalling user. The
; value comes from brand.windows.app_user_model_id.
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\{#GhosttyAppUserModelId}"; Flags: uninsdeletekey dontcreatekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\{#GhosttyAppUserModelId}"; Flags: uninsdeletekey dontcreatekey

; There is no [Run] entry to start the terminal when Setup finishes. Setup
; enables RedirectionGuard on its own process and child processes inherit it,
; so every shell in that window failed to follow junctions and symbolic links
; made without elevation, such as Scoop's.

[Code]
// PATH is edited in the registry hive that matches the install mode:
// HKLM for machine-wide installs, HKCU for per-user installs. The
// ChangesEnvironment directive makes Setup broadcast the change afterwards.

const
  MachineEnvironmentKey = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment';
  UserEnvironmentKey = 'Environment';

function EnvironmentRootKey: Integer;
begin
  if IsAdminInstallMode then
    Result := HKEY_LOCAL_MACHINE
  else
    Result := HKEY_CURRENT_USER;
end;

function EnvironmentSubKey: String;
begin
  if IsAdminInstallMode then
    Result := MachineEnvironmentKey
  else
    Result := UserEnvironmentKey;
end;

function PathContains(const Path, Dir: String): Boolean;
begin
  Result := Pos(';' + Uppercase(Dir) + ';', ';' + Uppercase(Path) + ';') > 0;
end;

procedure AddDirToPath(const Dir: String);
var
  Path: String;
begin
  if not RegQueryStringValue(EnvironmentRootKey, EnvironmentSubKey, 'Path', Path) then
    Path := '';
  if PathContains(Path, Dir) then
    exit;
  if (Path <> '') and (Path[Length(Path)] <> ';') then
    Path := Path + ';';
  Path := Path + Dir;
  if not RegWriteExpandStringValue(EnvironmentRootKey, EnvironmentSubKey, 'Path', Path) then
    Log('Failed to add ' + Dir + ' to PATH');
end;

procedure RemoveDirFromPath(const Dir: String);
var
  Path, Rebuilt, Entry: String;
  Start, Sep: Integer;
begin
  if not RegQueryStringValue(EnvironmentRootKey, EnvironmentSubKey, 'Path', Path) then
    exit;
  if not PathContains(Path, Dir) then
    exit;

  Rebuilt := '';
  Start := 1;
  while Start <= Length(Path) do
  begin
    Sep := Pos(';', Copy(Path, Start, Length(Path) - Start + 1));
    if Sep = 0 then
      Entry := Copy(Path, Start, Length(Path) - Start + 1)
    else
      Entry := Copy(Path, Start, Sep - 1);
    if (Entry <> '') and (Uppercase(Entry) <> Uppercase(Dir)) then
    begin
      if Rebuilt <> '' then
        Rebuilt := Rebuilt + ';';
      Rebuilt := Rebuilt + Entry;
    end;
    if Sep = 0 then
      break;
    Start := Start + Sep;
  end;

  if not RegWriteExpandStringValue(EnvironmentRootKey, EnvironmentSubKey, 'Path', Rebuilt) then
    Log('Failed to remove ' + Dir + ' from PATH');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('addtopath') then
    AddDirToPath(ExpandConstant('{app}\bin'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
    RemoveDirFromPath(ExpandConstant('{app}\bin'));
end;
