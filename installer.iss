; Tar Pano Yöneticisi - Inno Setup 7 Kurulum Betiği
#define AppName "Tar Pano Yöneticisi"
#define AppExeName "clipmgr.exe"
#define AppVersion "2.2"

[Setup]
AppId={{D7C4E912-8A3B-4F56-B2E1-6C9F3A84D521}
AppName={#AppName}
AppVersion={#AppVersion}
VersionInfoVersion=2.2.0.0
AppPublisher=Harun Güngör
AppPublisherURL=https://harun2.github.io/tar-pano-yoneticisi/
AppSupportURL=https://github.com/harun2/tar-pano-yoneticisi/issues
DefaultDirName={localappdata}\Programs\TarPanoYoneticisi
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=dist
OutputBaseFilename=TarPanoYoneticisi-Setup-v{#AppVersion}
SetupIconFile=res\app.ico
UninstallDisplayIcon={app}\{#AppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
turkish.TaskAutostart=Windows açıldığında otomatik başlat
turkish.GroupAutostart=Başlangıç:
turkish.TaskDesktopIcon=Masaüstüne kısayol oluştur
turkish.GroupAdditional=Ek görevler:
turkish.LaunchApp={#AppName} uygulamasını şimdi başlat

english.TaskAutostart=Start automatically when Windows starts
english.GroupAutostart=Startup:
english.TaskDesktopIcon=Create a desktop shortcut
english.GroupAdditional=Additional tasks:
english.LaunchApp=Launch {#AppName} now

[Tasks]
Name: "autostart"; Description: "{cm:TaskAutostart}"; GroupDescription: "{cm:GroupAutostart}"
Name: "desktopicon"; Description: "{cm:TaskDesktopIcon}"; GroupDescription: "{cm:GroupAdditional}"; Flags: unchecked

[Files]
Source: "bin\{#AppExeName}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\TarPanoYoneticisi"; ValueType: string; ValueName: "Language"; ValueData: "{code:GetAppLangCode}"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "TarPanoYoneticisi"; ValueData: """{app}\{#AppExeName}"""; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchApp}"; Flags: nowait postinstall skipifsilent

[Code]
function GetAppLangCode(Param: String): String;
begin
  if Lowercase(ActiveLanguage) = 'english' then
    Result := 'en'
  else
    Result := 'tr';
end;

procedure CloseRunningApp;
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM {#AppExeName}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(400);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM {#AppExeName}', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  CloseRunningApp;
  Result := '';
end;

function InitializeUninstall(): Boolean;
begin
  CloseRunningApp;
  Result := True;
end;
