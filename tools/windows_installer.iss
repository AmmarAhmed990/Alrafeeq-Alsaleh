; مثبّت نسخة الكمبيوتر (Inno Setup 6): يثبَّت للمستخدم الحالي بلا صلاحيات مدير.
; يستدعيه windows.yml:  ISCC /DMySrc=<مجلد البناء> /DMyVer=<الرقم> /DMyOut=<مجلد الإخراج> tools\windows_installer.iss
#define MyExe "alrafeeq_prayer.exe"
; نفس DesktopNotifier.appId
#define MyAumid "Alrafeeq.Alsaleh.Prayer"

[Setup]
AppId={{B0C6E1D4-52B7-4C0B-8E3C-0D7A5E9F2A63}
AppName=الرفيق الصالح
AppVersion={#MyVer}
AppPublisher=الرفيق الصالح
AppPublisherURL=https://alrafeeq-alsaleh.pages.dev
DefaultDirName={localappdata}\Programs\Alrafeeq
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#MyOut}
OutputBaseFilename=AlrafeeqSetup
SetupIconFile={#MySrc}\..\..\..\..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyExe}
UninstallDisplayName=الرفيق الصالح
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
#if FileExists(CompilerPath + "Languages\Arabic.isl")
Name: "ar"; MessagesFile: "compiler:Languages\Arabic.isl"
#endif
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#MySrc}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\الرفيق الصالح"; Filename: "{app}\{#MyExe}"; AppUserModelID: "{#MyAumid}"
Name: "{autodesktop}\الرفيق الصالح"; Filename: "{app}\{#MyExe}"; AppUserModelID: "{#MyAumid}"; Tasks: desktopicon

[Registry]
; يكتبهما التطبيق عند أول تشغيل، ويُحذفان مع إزالة البرنامج
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\{#MyAumid}"; Flags: uninsdeletekey dontcreatekey
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\PushNotifications\Backup\{#MyAumid}"; Flags: uninsdeletekey dontcreatekey

[Run]
Filename: "{app}\{#MyExe}"; Description: "{cm:LaunchProgram,الرفيق الصالح}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; يحذف التنبيهات المجدولة في ويندوز، وإلا بقيت تصل بعد إزالة البرنامج
Filename: "{app}\{#MyExe}"; Parameters: "--clear"; RunOnceId: "ClearAlerts"; Flags: runhidden
