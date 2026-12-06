; Instalador de Gestor de Vehículos para Windows (Inno Setup 6).
; El CI inyecta la versión y la carpeta del build:
;   ISCC /DMyAppVersion=1.2.0 /DSourceDir=...\build\windows\x64\runner\Release gestor_vehiculos.iss

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif

#define MyAppName "Gestor de Vehículos"
#define MyAppExeName "gestor_vehiculos.exe"

[Setup]
; Identifica la instalación entre versiones: un Setup nuevo actualiza la
; existente en vez de instalar otra al lado. No cambiar nunca.
AppId={{CF70A856-6EAE-470A-93C2-BDA71FFD683A}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
VersionInfoVersion={#MyAppVersion}
AppPublisher={#MyAppName}
; Por usuario en %LOCALAPPDATA%\Programs, sin pedir permisos de administrador:
; así la app puede actualizarse sola.
PrivilegesRequired=lowest
DefaultDirName={autopf}\Gestor de Vehiculos
DisableDirPage=yes
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; La app se cierra sola antes de que corra el Setup; si quedó abierta, se cierra.
CloseApplications=force
RestartApplications=no
OutputDir=installer_output
OutputBaseFilename=GestorVehiculos_Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

; Los assets de la versión anterior se borran antes de copiar los nuevos, para
; no dejar archivos huérfanos cuando un update quita o renombra recursos.
[InstallDelete]
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

; Sin skipifsilent: después de una actualización silenciosa, vuelve a abrir la app.
[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall
