unit AddLib.SelfTest;

interface

function RunAddLibSelfTest: Integer;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Win.Registry,
  Winapi.Windows,
  AddLib.PathTools,
  AddLib.BdsInfo,
  AddLib.FolderScan,
  AddLib.RegistryWriter,
  AddLib.Integrity;

const
  TestRootKeyPath = 'Software\AddLibTest';
  TestLibraryPrefix = 'Software\AddLibTest\Library';

var
  OutputLogFileName: string;

procedure WriteLine(Lines: TStringList; const Text: string);
begin
  Lines.Add(Text);
  if OutputLogFileName <> '' then
    TFile.AppendAllText(OutputLogFileName, Text + sLineBreak, TEncoding.UTF8);
end;

procedure AssertTrue(Lines: TStringList; var FailedCount: Integer;
  const Description: string; Condition: Boolean);
begin
  if Condition then
    WriteLine(Lines, '  LULUS  ' + Description)
  else
  begin
    Inc(FailedCount);
    WriteLine(Lines, '  GAGAL  ' + Description);
  end;
end;

function RegistryLastErrorText(Registry: TRegistry): string;
begin
  Result := Format('kode %d (%s)',
    [Registry.LastError, SysErrorMessage(Registry.LastError)]);
end;

procedure DeleteRegistryTree(RootKey: HKEY; const KeyPath: string);
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := RootKey;
    if Registry.KeyExists(KeyPath) then
      Registry.DeleteKey(KeyPath);
  finally
    Registry.Free;
  end;
end;

function CanWriteTestRegistry(out StatusText: string): Boolean;
var
  Registry: TRegistry;
begin
  Result := False;
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKey(TestRootKeyPath, True) then
    begin
      Result := True;
      StatusText := 'Registry uji dapat dibuka untuk ditulis.';
      Registry.CloseKey;
    end
    else
      StatusText := 'Registry uji tidak dapat dibuka/ditulis: ' +
        RegistryLastErrorText(Registry);
  finally
    Registry.Free;
  end;
end;

procedure WriteTestValue(const PlatformKeyName, ValueName, Value: string);
var
  Registry: TRegistry;
  KeyPath: string;
begin
  KeyPath := TestLibraryPrefix + '\' + PlatformKeyName;
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if not Registry.OpenKey(KeyPath, True) then
      raise Exception.Create('Tidak dapat membuat/membuka kunci uji: ' +
        KeyPath + ' (' + RegistryLastErrorText(Registry) + ')');
    Registry.WriteString(ValueName, Value);
  finally
    Registry.Free;
  end;
end;

function ReadTestValue(const PlatformKeyName, ValueName: string): string;
var
  Registry: TRegistry;
  KeyPath: string;
begin
  Result := '';
  KeyPath := TestLibraryPrefix + '\' + PlatformKeyName;
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if not Registry.OpenKeyReadOnly(KeyPath) then
      Exit;
    if Registry.ValueExists(ValueName) then
      Result := Registry.ReadString(ValueName);
  finally
    Registry.Free;
  end;
end;

function CountOccurrences(const PathList, CandidatePath: string): Integer;
var
  Segment: string;
begin
  Result := 0;
  for Segment in SplitPathList(PathList) do
    if PathsReferToSameLocation(Segment, CandidatePath) then
      Inc(Result);
end;

function TestKeyStillExists: Boolean;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Result := Registry.KeyExists(TestRootKeyPath);
  finally
    Registry.Free;
  end;
end;

function RunAddLibSelfTest: Integer;
var
  Lines: TStringList;
  FailedCount: Integer;
  OutputFileName: string;
  WorkBase: string;
  WorkRoot: string;
  ExistingLibrary: string;
  NewFolderOne: string;
  NewFolderTwo: string;
  BrowseOld: string;
  BackupDirectory: string;
  Writer: TLibraryPathWriter;
  Requests: TArray<TLibraryWriteRequest>;
  BatchResult: TLibraryWriteBatchResult;
  SecondResult: TLibraryWriteBatchResult;
  Win32Search: string;
  Win32Browse: string;
  Win64Search: string;
  Versions: TArray<TBdsVersionInfo>;
  VersionInfo: TBdsVersionInfo;
  PlatformInfo: TBdsPlatformInfo;
  ScanRoot: string;
  Scanned: TScannedFolder;
  ScanOptions: TFolderScanOptions;
  MergeResult: TPathMergeResult;
  BackupSample: string;
  PreviewWriter: TLibraryPathWriter;
  PreviewBatch: TLibraryWriteBatchResult;
  PlannedFiles: TArray<string>;
  RegistryWritable: Boolean;
  RegistryStatus: string;
begin
  FailedCount := 0;
  Lines := TStringList.Create;
  Writer := nil;
  Scanned := nil;
  try
    if ParamCount >= 2 then
      OutputFileName := ParamStr(2)
    else if (ParamCount = 1) and (not SameText(ParamStr(1), '--uji')) then
      OutputFileName := ParamStr(1)
    else
      OutputFileName := TPath.Combine(
        ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))),
        'uji-hasil.txt');
    OutputLogFileName := OutputFileName;
    TFile.WriteAllText(OutputFileName, 'Mulai uji AddLib' + sLineBreak, TEncoding.UTF8);

    WorkBase := ExcludeTrailingPathDelimiter(ExtractFilePath(OutputFileName));
    if WorkBase = '' then
      WorkBase := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    if WorkBase = '' then
      WorkBase := ExcludeTrailingPathDelimiter(TPath.GetTempPath);
    WorkRoot := TPath.Combine(WorkBase,
      'AddLib-uji-kerja-' + FormatDateTime('yyyymmdd-hhnnss', Now));
    ExistingLibrary := TPath.Combine(TPath.Combine(WorkRoot, 'SudahAda'), 'Lib');
    NewFolderOne := TPath.Combine(TPath.Combine(WorkRoot, 'Baru'), 'Satu');
    NewFolderTwo := TPath.Combine(TPath.Combine(WorkRoot, 'Baru'), 'Dua');
    BrowseOld := TPath.Combine(WorkRoot, 'BrowseLama');
    BackupDirectory := TPath.Combine(WorkRoot, 'cadangan');
    ScanRoot := TPath.Combine(WorkRoot, 'Pohon');

    TDirectory.CreateDirectory(ExistingLibrary);
    TDirectory.CreateDirectory(NewFolderOne);
    TDirectory.CreateDirectory(NewFolderTwo);
    TDirectory.CreateDirectory(BrowseOld);
    TDirectory.CreateDirectory(BackupDirectory);
    TDirectory.CreateDirectory(TPath.Combine(ScanRoot, 'Source'));
    TDirectory.CreateDirectory(TPath.Combine(ScanRoot, 'Kosong'));
    TFile.WriteAllText(TPath.Combine(TPath.Combine(ScanRoot, 'Source'),
      'Contoh.pas'), 'unit Contoh;' + sLineBreak + 'interface' + sLineBreak +
      'implementation' + sLineBreak + 'end.');

    WriteLine(Lines, 'Uji AddLib (kunci registry: HKCU\Software\AddLibTest)');
    WriteLine(Lines, 'Integritas proses: ' + CurrentProcessIntegrityName);
    WriteLine(Lines, 'Berkas proses: ' + ParamStr(0));
    WriteLine(Lines, 'Berkas hasil: ' + OutputFileName);
    WriteLine(Lines, 'Folder kerja: ' + WorkRoot);
    WriteLine(Lines, '');

    WriteLine(Lines, '1. Normalize dan deteksi duplikat');
    AssertTrue(Lines, FailedCount,
      'Trailing delimiter dianggap path yang sama',
      PathsReferToSameLocation(ExistingLibrary, ExistingLibrary + '\'));
    MergeResult := MergeNewPaths(ExistingLibrary + ';' + ExistingLibrary + '\',
      [ExistingLibrary + '\', NewFolderOne, NewFolderOne + '\', NewFolderTwo]);
    AssertTrue(Lines, FailedCount, 'Path baru yang unik ditambah dua folder',
      (Length(MergeResult.PathsAdded) = 2) and MergeResult.Changed);
    AssertTrue(Lines, FailedCount, 'Duplikat path yang sudah ada dilewati',
      Length(MergeResult.PathsSkippedAsDuplicate) = 2);
    AssertTrue(Lines, FailedCount, 'Hasil gabungan mengandung folder baru sekali',
      (CountOccurrences(MergeResult.ResultingList, NewFolderOne) = 1) and
      (CountOccurrences(MergeResult.ResultingList, NewFolderTwo) = 1));

    WriteLine(Lines, '');
    WriteLine(Lines, '2. Pindai folder sumber');
    ScanOptions.IncludeRootFolder := True;
    ScanOptions.SourceFoldersOnly := True;
    Scanned := ScanFolderTree(ScanRoot, ScanOptions);
    AssertTrue(Lines, FailedCount, 'Pohon hasil pindai tersedia', Scanned <> nil);
    if Scanned <> nil then
    begin
      AssertTrue(Lines, FailedCount, 'Folder Source terdeteksi berisi sumber',
        (Scanned.Children.Count = 1) and
        SameText(Scanned.Children[0].FolderName, 'Source') and
        Scanned.Children[0].ContainsSourceFiles);
      AssertTrue(Lines, FailedCount,
        'Folder kosong tidak masuk jika filter sumber aktif',
        Scanned.Children.Count = 1);
    end;

    WriteLine(Lines, '');
    WriteLine(Lines, '3. Cadangan berkas .reg (tanpa menulis registry)');
    Writer := TLibraryPathWriter.Create(HKEY_CURRENT_USER, TestLibraryPrefix,
      BackupDirectory);
    Writer.DryRun := True;
    BackupSample := Writer.ExportValueToRegFile(
      TestLibraryPrefix + '\Win32', LibraryValueNameSearchPath,
      ExistingLibrary + ';' + ExistingLibrary + '\',
      TPath.Combine(BackupDirectory, 'contoh-cadangan.reg'));
    AssertTrue(Lines, FailedCount, 'Berkas cadangan .reg dibuat',
      TFile.Exists(BackupSample));
    if TFile.Exists(BackupSample) then
      AssertTrue(Lines, FailedCount, 'Cadangan memuat nilai Search Path lama',
        Pos(StringReplace(ExistingLibrary, '\', '\\', [rfReplaceAll]), TFile.ReadAllText(BackupSample, TEncoding.Unicode)) > 0);

    WriteLine(Lines, '');
    WriteLine(Lines, '3b. Ekspor hasil rencana ke berkas .reg');
    PreviewWriter := TLibraryPathWriter.Create(HKEY_CURRENT_USER, TestLibraryPrefix,
      BackupDirectory);
    try
      PreviewBatch := Default(TLibraryWriteBatchResult);
      SetLength(PreviewBatch.Items, 1);
      PreviewBatch.Items[0].PlatformKeyName := 'Win32';
      PreviewBatch.Items[0].PathKind := lpkSearchPath;
      PreviewBatch.Items[0].RegistryKeyPath := TestLibraryPrefix + '\Win32';
      PreviewBatch.Items[0].ValueName := LibraryValueNameSearchPath;
      PreviewBatch.Items[0].ResultingValue := NewFolderOne;
      PreviewBatch.Items[0].MergeResult := MergeNewPaths('', [NewFolderOne]);
      PlannedFiles := PreviewWriter.ExportPlannedResultsToRegFiles(PreviewBatch,
        BackupDirectory);
      AssertTrue(Lines, FailedCount, 'Berkas rencana .reg dibuat',
        (Length(PlannedFiles) = 1) and TFile.Exists(PlannedFiles[0]));
      if (Length(PlannedFiles) = 1) and TFile.Exists(PlannedFiles[0]) then
        AssertTrue(Lines, FailedCount, 'Berkas rencana memuat folder baru',
          Pos(StringReplace(NewFolderOne, '\', '\\', [rfReplaceAll]),
            TFile.ReadAllText(PlannedFiles[0], TEncoding.Unicode)) > 0);
    finally
      PreviewWriter.Free;
    end;

    WriteLine(Lines, '');
    WriteLine(Lines, '4. Tulis ke kunci registry uji (bukan kunci Embarcadero)');
    RegistryWritable := CanWriteTestRegistry(RegistryStatus);
    WriteLine(Lines, '  ' + RegistryStatus);
    if not RegistryWritable then
    begin
      WriteLine(Lines,
        '  DILEWATI penulisan registry di sesi ini.');
      if CurrentProcessIsLowIntegrity then
        WriteLine(Lines, '  ' + LowIntegrityExplanation.Replace(sLineBreak, sLineBreak + '  '));
    end
    else
    begin
      DeleteRegistryTree(HKEY_CURRENT_USER, TestRootKeyPath);
      WriteTestValue('Win32', LibraryValueNameSearchPath,
        ExistingLibrary + ';' + ExistingLibrary + '\');
      WriteTestValue('Win32', LibraryValueNameBrowsingPath, BrowseOld);
      WriteTestValue('Win64', LibraryValueNameSearchPath, ExistingLibrary);

      Writer.DryRun := False;
      SetLength(Requests, 3);
      Requests[0].PlatformKeyName := 'Win32';
      Requests[0].PathKind := lpkSearchPath;
      Requests[0].NewPaths := [ExistingLibrary + '\', NewFolderOne, NewFolderTwo,
        NewFolderOne + '\'];
      Requests[1].PlatformKeyName := 'Win32';
      Requests[1].PathKind := lpkBrowsingPath;
      Requests[1].NewPaths := [NewFolderOne];
      Requests[2].PlatformKeyName := 'Win64';
      Requests[2].PathKind := lpkSearchPath;
      Requests[2].NewPaths := [NewFolderOne, NewFolderTwo];

      BatchResult := Writer.ApplyRequests(Requests);
      AssertTrue(Lines, FailedCount, 'Tiga permintaan diterapkan tanpa gagal',
        (Length(BatchResult.Items) = 3) and (BatchResult.FailedCount = 0));
      AssertTrue(Lines, FailedCount, 'Ada nilai yang ditulis',
        BatchResult.WrittenCount = 3);
      AssertTrue(Lines, FailedCount, 'Berkas cadangan .reg dibuat saat menulis',
        (BatchResult.Items[0].BackupFileName <> '') and
        TFile.Exists(BatchResult.Items[0].BackupFileName) and
        TFile.Exists(BatchResult.Items[1].BackupFileName) and
        TFile.Exists(BatchResult.Items[2].BackupFileName));

      Win32Search := ReadTestValue('Win32', LibraryValueNameSearchPath);
      Win32Browse := ReadTestValue('Win32', LibraryValueNameBrowsingPath);
      Win64Search := ReadTestValue('Win64', LibraryValueNameSearchPath);

      AssertTrue(Lines, FailedCount,
        'Win32 Search Path menambah folder baru sekali, tanpa menambah ulang yang lama',
        (CountOccurrences(Win32Search, ExistingLibrary) >= 1) and
        (CountOccurrences(Win32Search, NewFolderOne) = 1) and
        (CountOccurrences(Win32Search, NewFolderTwo) = 1));
      AssertTrue(Lines, FailedCount, 'Win32 Browsing Path berisi folder baru',
        (CountOccurrences(Win32Browse, BrowseOld) = 1) and
        (CountOccurrences(Win32Browse, NewFolderOne) = 1));
      AssertTrue(Lines, FailedCount, 'Win64 Search Path berisi dua folder baru',
        (CountOccurrences(Win64Search, ExistingLibrary) = 1) and
        (CountOccurrences(Win64Search, NewFolderOne) = 1) and
        (CountOccurrences(Win64Search, NewFolderTwo) = 1));

      SecondResult := Writer.ApplyRequests(Requests);
      AssertTrue(Lines, FailedCount, 'Penulisan kedua tidak mengubah nilai (idempoten)',
        (SecondResult.WrittenCount = 0) and (SecondResult.AddedCount = 0) and
        SameText(ReadTestValue('Win32', LibraryValueNameSearchPath), Win32Search));
    end;

    WriteLine(Lines, '');
    WriteLine(Lines, '5. Deteksi versi BDS terpasang (hanya baca, tanpa menulis)');
    Versions := DiscoverInstalledBdsVersions;
    WriteLine(Lines, '  Jumlah versi terdeteksi: ' + IntToStr(Length(Versions)));
    for VersionInfo in Versions do
    begin
      WriteLine(Lines, '  - ' + VersionInfo.DisplayCaption);
      WriteLine(Lines, '    RootDir: ' + VersionInfo.RootDirectory);
      WriteLine(Lines, '    App: ' + VersionInfo.IdeExecutablePath);
      WriteLine(Lines, '    FileVersion: ' + VersionInfo.IdeFileVersion);
      WriteLine(Lines, '    Library: HKCU\' + VersionInfo.LibraryKeyPath);
      for PlatformInfo in VersionInfo.Platforms do
        WriteLine(Lines, Format('      %s  SearchPath=%s  BrowsingPath=%s',
          [PlatformInfo.DisplayCaption,
           BoolToStr(PlatformInfo.HasSearchPath, True),
           BoolToStr(PlatformInfo.HasBrowsingPath, True)]));
    end;
    AssertTrue(Lines, FailedCount, 'Setidaknya satu versi BDS terdeteksi pada mesin ini',
      Length(Versions) >= 1);

    WriteLine(Lines, '');
    WriteLine(Lines, '6. Bersihkan kunci uji dan folder kerja');
    if RegistryWritable then
    begin
      DeleteRegistryTree(HKEY_CURRENT_USER, TestRootKeyPath);
      AssertTrue(Lines, FailedCount, 'Kunci HKCU\Software\AddLibTest sudah dihapus',
        not TestKeyStillExists);
    end
    else
      WriteLine(Lines, '  Tidak ada kunci uji yang ditulis oleh AddLib pada sesi ini.');

    WriteLine(Lines, '');
    if FailedCount = 0 then
    begin
      WriteLine(Lines, 'HASIL: SEMUA UJI LULUS');
      Result := 0;
    end
    else
    begin
      WriteLine(Lines, 'HASIL: GAGAL, jumlah assersi gagal = ' + IntToStr(FailedCount));
      Result := 1;
    end;

    Lines.SaveToFile(OutputFileName, TEncoding.UTF8);
  finally
    Scanned.Free;
    Writer.Free;
    try
      if TDirectory.Exists(WorkRoot) then
        TDirectory.Delete(WorkRoot, True);
    except
    end;
    Lines.Free;
  end;
end;

end.
