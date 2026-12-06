unit AddLib.BdsInfo;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.Win.Registry,
  Winapi.Windows,
  Winapi.TlHelp32;

type
  TBdsPlatformInfo = record
    RegistryKeyName: string;
    HasSearchPath: Boolean;
    HasBrowsingPath: Boolean;
    function DisplayCaption: string;
  end;

  TBdsVersionInfo = record
    BdsKeyName: string;
    ProductVersion: string;
    RootDirectory: string;
    IdeExecutablePath: string;
    IdeFileVersion: string;
    Platforms: TArray<TBdsPlatformInfo>;
    function DisplayCaption: string;
    function IsInstalled: Boolean;
    function LibraryKeyPath: string;
  end;

  TBdsProcessInfo = record
    ProcessId: DWORD;
    ExecutablePath: string;
  end;

function KnownDelphiProductName(const BdsKeyName: string): string;
function KnownPlatformDisplayName(const RegistryKeyName: string): string;
function DiscoverInstalledBdsVersions: TArray<TBdsVersionInfo>;
function ListRunningBdsProcesses: TArray<TBdsProcessInfo>;
function LibraryValueNameSearchPath: string;
function LibraryValueNameBrowsingPath: string;

implementation

const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  LibraryRootPath = 'Software\Embarcadero\BDS';
  LibraryHiveName = 'Library';
  ValueSearchPath = 'Search Path';
  ValueBrowsingPath = 'Browsing Path';

function QueryFullProcessImageName(ProcessHandle: THandle; Flags: DWORD;
  ImageName: LPWSTR; var NameSize: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'QueryFullProcessImageNameW';

function LibraryValueNameSearchPath: string;
begin
  Result := ValueSearchPath;
end;

function LibraryValueNameBrowsingPath: string;
begin
  Result := ValueBrowsingPath;
end;

function KnownDelphiProductName(const BdsKeyName: string): string;
begin
  if SameText(BdsKeyName, '6.0') then
    Result := 'Delphi 2009'
  else if SameText(BdsKeyName, '7.0') then
    Result := 'Delphi 2010'
  else if SameText(BdsKeyName, '8.0') then
    Result := 'Delphi XE'
  else if SameText(BdsKeyName, '9.0') then
    Result := 'Delphi XE2'
  else if SameText(BdsKeyName, '10.0') then
    Result := 'Delphi XE3'
  else if SameText(BdsKeyName, '11.0') then
    Result := 'Delphi XE4'
  else if SameText(BdsKeyName, '12.0') then
    Result := 'Delphi XE5'
  else if SameText(BdsKeyName, '14.0') then
    Result := 'Delphi XE6'
  else if SameText(BdsKeyName, '15.0') then
    Result := 'Delphi XE7'
  else if SameText(BdsKeyName, '16.0') then
    Result := 'Delphi XE8'
  else if SameText(BdsKeyName, '17.0') then
    Result := 'Delphi 10 Seattle'
  else if SameText(BdsKeyName, '18.0') then
    Result := 'Delphi 10.1 Berlin'
  else if SameText(BdsKeyName, '19.0') then
    Result := 'Delphi 10.2 Tokyo'
  else if SameText(BdsKeyName, '20.0') then
    Result := 'Delphi 10.3 Rio'
  else if SameText(BdsKeyName, '21.0') then
    Result := 'Delphi 10.4 Sydney'
  else if SameText(BdsKeyName, '22.0') then
    Result := 'Delphi 11'
  else if SameText(BdsKeyName, '23.0') then
    Result := 'Delphi 12'
  else if SameText(BdsKeyName, '37.0') then
    Result := 'Delphi 13'
  else
    Result := '';
end;

function KnownPlatformDisplayName(const RegistryKeyName: string): string;
begin
  if SameText(RegistryKeyName, 'Win32') then
    Result := 'Windows 32-bit'
  else if SameText(RegistryKeyName, 'Win64') then
    Result := 'Windows 64-bit'
  else if SameText(RegistryKeyName, 'Win64x') then
    Result := 'Windows 64-bit (Modern)'
  else if SameText(RegistryKeyName, 'WinARM64EC') then
    Result := 'Windows on Arm 64-bit (EC)'
  else if SameText(RegistryKeyName, 'Android32') then
    Result := 'Android 32-bit'
  else if SameText(RegistryKeyName, 'Android64') then
    Result := 'Android 64-bit'
  else if SameText(RegistryKeyName, 'Linux64') then
    Result := 'Linux 64-bit'
  else if SameText(RegistryKeyName, 'iOSDevice32') then
    Result := 'iOS Device 32-bit'
  else if SameText(RegistryKeyName, 'iOSDevice64') then
    Result := 'iOS Device 64-bit'
  else if SameText(RegistryKeyName, 'iOSSimulator') then
    Result := 'iOS Simulator'
  else if SameText(RegistryKeyName, 'iOSSimARM64') then
    Result := 'iOS Simulator ARM64'
  else if SameText(RegistryKeyName, 'OSX64') then
    Result := 'macOS 64-bit'
  else if SameText(RegistryKeyName, 'OSXARM64') then
    Result := 'macOS ARM64'
  else
    Result := '';
end;

function TBdsPlatformInfo.DisplayCaption: string;
var
  FriendlyName: string;
begin
  FriendlyName := KnownPlatformDisplayName(RegistryKeyName);
  if FriendlyName <> '' then
    Result := Format('%s (%s)', [FriendlyName, RegistryKeyName])
  else
    Result := RegistryKeyName;
end;

function TBdsVersionInfo.DisplayCaption: string;
var
  ProductName: string;
begin
  ProductName := KnownDelphiProductName(BdsKeyName);
  if ProductName <> '' then
    Result := Format('%s (%s)', [ProductName, BdsKeyName])
  else if ProductVersion <> '' then
    Result := Format('RAD Studio / BDS %s (ProductVersion %s)',
      [BdsKeyName, ProductVersion])
  else
    Result := Format('RAD Studio / BDS %s', [BdsKeyName]);
end;

function TBdsVersionInfo.IsInstalled: Boolean;
begin
  Result :=
    ((RootDirectory <> '') and TDirectory.Exists(RootDirectory)) or
    ((IdeExecutablePath <> '') and TFile.Exists(IdeExecutablePath)) or
    (Length(Platforms) > 0);
end;

function TBdsVersionInfo.LibraryKeyPath: string;
begin
  Result := LibraryRootPath + '\' + BdsKeyName + '\' + LibraryHiveName;
end;

function ReadFileVersionString(const FileName: string): string;
var
  InfoSize: DWORD;
  HandleValue: DWORD;
  Buffer: Pointer;
  FileInfo: PVSFixedFileInfo;
  InfoLength: UINT;
begin
  Result := '';
  if (FileName = '') or (not TFile.Exists(FileName)) then
    Exit;

  InfoSize := GetFileVersionInfoSize(PChar(FileName), HandleValue);
  if InfoSize = 0 then
    Exit;

  GetMem(Buffer, InfoSize);
  try
    if not GetFileVersionInfo(PChar(FileName), HandleValue, InfoSize, Buffer) then
      Exit;
    if not VerQueryValue(Buffer, '\', Pointer(FileInfo), InfoLength) then
      Exit;
    if InfoLength = 0 then
      Exit;
    Result := Format('%d.%d.%d.%d',
      [HiWord(FileInfo.dwFileVersionMS),
       LoWord(FileInfo.dwFileVersionMS),
       HiWord(FileInfo.dwFileVersionLS),
       LoWord(FileInfo.dwFileVersionLS)]);
  finally
    FreeMem(Buffer);
  end;
end;

procedure CollectVersionKeyNames(RootKey: HKEY; const KeyPath: string;
  KeyNames: TStringList);
var
  Registry: TRegistry;
  FoundNames: TStringList;
  NameIndex: Integer;
begin
  Registry := TRegistry.Create(KEY_READ);
  FoundNames := TStringList.Create;
  try
    Registry.RootKey := RootKey;
    if not Registry.OpenKeyReadOnly(KeyPath) then
      Exit;
    Registry.GetKeyNames(FoundNames);
    for NameIndex := 0 to FoundNames.Count - 1 do
    begin
      if (FoundNames[NameIndex] <> '') and
        (KeyNames.IndexOf(FoundNames[NameIndex]) < 0) then
        KeyNames.Add(FoundNames[NameIndex]);
    end;
  finally
    FoundNames.Free;
    Registry.Free;
  end;
end;

function ReadRegistryString(RootKey: HKEY; const KeyPath, ValueName: string): string;
var
  Registry: TRegistry;
begin
  Result := '';
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := RootKey;
    if not Registry.OpenKeyReadOnly(KeyPath) then
      Exit;
    if Registry.ValueExists(ValueName) then
      Result := Registry.ReadString(ValueName);
  finally
    Registry.Free;
  end;
end;

function FirstNonEmpty(const LeftValue, RightValue: string): string;
begin
  if Trim(LeftValue) <> '' then
    Result := Trim(LeftValue)
  else
    Result := Trim(RightValue);
end;

function PlatformSortRank(const RegistryKeyName: string): Integer;
begin
  if SameText(RegistryKeyName, 'Win32') then
    Result := 10
  else if SameText(RegistryKeyName, 'Win64') then
    Result := 20
  else if SameText(RegistryKeyName, 'Win64x') then
    Result := 30
  else if SameText(RegistryKeyName, 'WinARM64EC') then
    Result := 40
  else if SameText(RegistryKeyName, 'Android32') then
    Result := 50
  else if SameText(RegistryKeyName, 'Android64') then
    Result := 60
  else if SameText(RegistryKeyName, 'Linux64') then
    Result := 70
  else
    Result := 1000;
end;

function ComparePlatformNames(const LeftName, RightName: string): Integer;
var
  LeftRank: Integer;
  RightRank: Integer;
begin
  LeftRank := PlatformSortRank(LeftName);
  RightRank := PlatformSortRank(RightName);
  if LeftRank <> RightRank then
    Result := LeftRank - RightRank
  else
    Result := CompareText(LeftName, RightName);
end;

function LoadPlatforms(const BdsKeyName: string): TArray<TBdsPlatformInfo>;
var
  Registry: TRegistry;
  PlatformNames: TStringList;
  LibraryKey: string;
  PlatformKey: string;
  NameIndex: Integer;
  Collected: TList<TBdsPlatformInfo>;
  PlatformInfo: TBdsPlatformInfo;
  SortedNames: TStringList;
  LeftIndex: Integer;
  RightIndex: Integer;
  TemporaryName: string;
begin
  Collected := TList<TBdsPlatformInfo>.Create;
  Registry := TRegistry.Create(KEY_READ);
  PlatformNames := TStringList.Create;
  try
    LibraryKey := LibraryRootPath + '\' + BdsKeyName + '\' + LibraryHiveName;
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKeyReadOnly(LibraryKey) then
    begin
      Registry.GetKeyNames(PlatformNames);
      Registry.CloseKey;
    end;

    SortedNames := TStringList.Create;
    try
      SortedNames.Assign(PlatformNames);
      for LeftIndex := 0 to SortedNames.Count - 2 do
        for RightIndex := LeftIndex + 1 to SortedNames.Count - 1 do
          if ComparePlatformNames(SortedNames[LeftIndex],
            SortedNames[RightIndex]) > 0 then
          begin
            TemporaryName := SortedNames[LeftIndex];
            SortedNames[LeftIndex] := SortedNames[RightIndex];
            SortedNames[RightIndex] := TemporaryName;
          end;

      for NameIndex := 0 to SortedNames.Count - 1 do
      begin
        PlatformKey := LibraryKey + '\' + SortedNames[NameIndex];
        if not Registry.OpenKeyReadOnly(PlatformKey) then
          Continue;
        try
          PlatformInfo := Default(TBdsPlatformInfo);
          PlatformInfo.RegistryKeyName := SortedNames[NameIndex];
          PlatformInfo.HasSearchPath := Registry.ValueExists(ValueSearchPath);
          PlatformInfo.HasBrowsingPath := Registry.ValueExists(ValueBrowsingPath);
          if PlatformInfo.HasSearchPath or PlatformInfo.HasBrowsingPath then
            Collected.Add(PlatformInfo);
        finally
          Registry.CloseKey;
        end;
      end;
    finally
      SortedNames.Free;
    end;

    Result := Collected.ToArray;
  finally
    PlatformNames.Free;
    Registry.Free;
    Collected.Free;
  end;
end;

function DiscoverInstalledBdsVersions: TArray<TBdsVersionInfo>;
var
  VersionNames: TStringList;
  Collected: TList<TBdsVersionInfo>;
  NameIndex: Integer;
  VersionInfo: TBdsVersionInfo;
  VersionKeyPath: string;
  UserRootDir: string;
  MachineRootDir: string;
  UserApp: string;
  MachineApp: string;
  UserProduct: string;
  MachineProduct: string;
  MachineWowRootDir: string;
  MachineWowApp: string;
  MachineWowProduct: string;
begin
  VersionNames := TStringList.Create;
  Collected := TList<TBdsVersionInfo>.Create;
  try
    VersionNames.CaseSensitive := False;
    CollectVersionKeyNames(HKEY_CURRENT_USER, LibraryRootPath, VersionNames);
    CollectVersionKeyNames(HKEY_LOCAL_MACHINE, LibraryRootPath, VersionNames);
    CollectVersionKeyNames(HKEY_LOCAL_MACHINE,
      'Software\WOW6432Node\Embarcadero\BDS', VersionNames);

    for NameIndex := 0 to VersionNames.Count - 1 do
    begin
      VersionKeyPath := LibraryRootPath + '\' + VersionNames[NameIndex];
      UserRootDir := ReadRegistryString(HKEY_CURRENT_USER, VersionKeyPath, 'RootDir');
      UserApp := ReadRegistryString(HKEY_CURRENT_USER, VersionKeyPath, 'App');
      UserProduct := ReadRegistryString(HKEY_CURRENT_USER, VersionKeyPath,
        'ProductVersion');
      MachineRootDir := ReadRegistryString(HKEY_LOCAL_MACHINE, VersionKeyPath, 'RootDir');
      MachineApp := ReadRegistryString(HKEY_LOCAL_MACHINE, VersionKeyPath, 'App');
      MachineProduct := ReadRegistryString(HKEY_LOCAL_MACHINE, VersionKeyPath,
        'ProductVersion');
      MachineWowRootDir := ReadRegistryString(HKEY_LOCAL_MACHINE,
        'Software\WOW6432Node\Embarcadero\BDS\' + VersionNames[NameIndex], 'RootDir');
      MachineWowApp := ReadRegistryString(HKEY_LOCAL_MACHINE,
        'Software\WOW6432Node\Embarcadero\BDS\' + VersionNames[NameIndex], 'App');
      MachineWowProduct := ReadRegistryString(HKEY_LOCAL_MACHINE,
        'Software\WOW6432Node\Embarcadero\BDS\' + VersionNames[NameIndex],
        'ProductVersion');

      VersionInfo := Default(TBdsVersionInfo);
      VersionInfo.BdsKeyName := VersionNames[NameIndex];
      VersionInfo.ProductVersion := FirstNonEmpty(UserProduct,
        FirstNonEmpty(MachineProduct, MachineWowProduct));
      VersionInfo.RootDirectory := FirstNonEmpty(UserRootDir,
        FirstNonEmpty(MachineRootDir, MachineWowRootDir));
      VersionInfo.IdeExecutablePath := FirstNonEmpty(UserApp,
        FirstNonEmpty(MachineApp, MachineWowApp));
      VersionInfo.IdeFileVersion := ReadFileVersionString(
        VersionInfo.IdeExecutablePath);
      VersionInfo.Platforms := LoadPlatforms(VersionInfo.BdsKeyName);

      if VersionInfo.IsInstalled then
        Collected.Add(VersionInfo);
    end;

    Result := Collected.ToArray;
  finally
    Collected.Free;
    VersionNames.Free;
  end;
end;

function QueryProcessImagePath(ProcessId: DWORD): string;
var
  ProcessHandle: THandle;
  PathBuffer: array[0..MAX_PATH] of Char;
  PathLength: DWORD;
begin
  Result := '';
  ProcessHandle := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, ProcessId);
  if ProcessHandle = 0 then
    Exit;
  try
    PathLength := MAX_PATH;
    PathBuffer[0] := #0;
    if QueryFullProcessImageName(ProcessHandle, 0, PathBuffer, PathLength) then
      Result := PathBuffer;
  finally
    CloseHandle(ProcessHandle);
  end;
end;

function ListRunningBdsProcesses: TArray<TBdsProcessInfo>;
var
  Snapshot: THandle;
  Entry: TProcessEntry32;
  Collected: TList<TBdsProcessInfo>;
  ProcessInfo: TBdsProcessInfo;
begin
  Collected := TList<TBdsProcessInfo>.Create;
  try
    Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if Snapshot = INVALID_HANDLE_VALUE then
      Exit(Collected.ToArray);
    try
      Entry.dwSize := SizeOf(TProcessEntry32);
      if Process32First(Snapshot, Entry) then
        repeat
          if SameText(Entry.szExeFile, 'bds.exe') then
          begin
            ProcessInfo.ProcessId := Entry.th32ProcessID;
            ProcessInfo.ExecutablePath := QueryProcessImagePath(Entry.th32ProcessID);
            Collected.Add(ProcessInfo);
          end;
        until not Process32Next(Snapshot, Entry);
    finally
      CloseHandle(Snapshot);
    end;
    Result := Collected.ToArray;
  finally
    Collected.Free;
  end;
end;

end.
