#ifndef Release
  #error Set Release to a supported version
#endif
#if Release == "0.6"
  #define Payload "MyLab06.exe"
#elif Release == "0.7"
  #define Payload "..\V0.7\MyLab.exe"
#elif Release == "0.7.1"
  #define Payload "..\V0.7.1\MyLab.exe"
#elif Release == "0.8"
  #define Payload "..\V0.8\MyLab.exe"
#elif Release == "0.9"
  #define Payload "..\V0.9\MyLab.exe"
#elif Release == "0.9.1"
  #define Payload "..\V0.9.1\MyLab.exe"
#elif Release == "0.9.2"
  #define Payload "..\V0.9.2\MyLab.exe"
#elif Release == "1.0"
  #define Payload "..\V1.0\MyLab.exe"
#elif Release == "0.10"
  #define Payload "..\V0.10\MyLab.exe"
#else
  #error Unknown version
#endif
#define Product "MyLab V" + Release
[Setup]
AppId=MyLab-FPS-{#Release}
AppName={#Product}
AppVersion={#Release}
AppVerName={#Product}
AppPublisher=MyLab
#if Release == "0.9.2"
VersionInfoVersion=0.9.2.0
#elif Release == "0.9.1"
VersionInfoVersion=0.9.1.0
#elif Release == "0.7.1"
VersionInfoVersion=0.7.1.0
#else
VersionInfoVersion={#Release}.0.0
#endif
VersionInfoDescription={#Product} 安装程序
DefaultDirName={localappdata}\Programs\{#Product}
DefaultGroupName={#Product}
DisableDirPage=no
DisableProgramGroupPage=yes
AllowNoIcons=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#if Release == "1.0"
SetupIconFile=..\..\branding\MyLab.ico
#else
SetupIconFile=MyLab.ico
#endif
UninstallDisplayIcon={app}\MyLab.exe
OutputDir=dist
OutputBaseFilename=MyLab_Setup_V{#Release}
Compression=lzma2/normal
SolidCompression=yes
WizardStyle=modern
UsePreviousTasks=no
CloseApplications=no
SetupMutex=MyLabSetupExclusive
[Languages]
Name: "zhcn"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "快捷方式"
[Files]
Source: "{#Payload}"; DestDir: "{app}"; DestName: "MyLab.exe"; Flags: ignoreversion
Source: "{#Release}.ini"; DestDir: "{app}"; DestName: "MyLab.install.ini"; Flags: ignoreversion
[Icons]
Name: "{userprograms}\{#Product}"; Filename: "{app}\MyLab.exe"; WorkingDir: "{app}"; Check: CreateMenuLink
Name: "{userdesktop}\{#Product}"; Filename: "{app}\MyLab.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: CreateDesktopLink
[Run]
Filename: "{app}\MyLab.exe"; WorkingDir: "{app}"; Description: "启动 {#Product}"; Flags: nowait postinstall skipifsilent
[Code]
function CreateDesktopLink: Boolean;
begin
  Result := not FileExists(ExpandConstant('{userdesktop}\{#Product}.lnk'));
end;

function CreateMenuLink: Boolean;
begin
  Result := not WizardNoIcons and not FileExists(ExpandConstant('{userprograms}\{#Product}.lnk'));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  folder, existing: String;
begin
  Result := '';
  folder := AddBackslash(ExpandConstant('{app}'));
  existing := GetIniString('Install', 'Release', '', folder + 'MyLab.install.ini');
  if (existing <> '{#Release}') and ((existing <> '') or FileExists(folder + 'MyLab.exe') or FileExists(folder + 'unins000.exe') or FileExists(folder + 'MyLab.install.ini')) then
    Result := '此文件夹中已有其他版本或程序。请为 {#Product} 选择独立的安装目录。';
end;
