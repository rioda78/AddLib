unit AddLib.RegistryWriter;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.Win.Registry,
  Winapi.Windows,
  AddLib.PathTools,
  AddLib.BdsInfo,
  AddLib.Integrity;

type
  TLibraryPathKind = (lpkSearchPath, lpkBrowsingPath);

  TLibraryWriteRequest = record
    PlatformKeyName: string;
    PathKind: TLibraryPathKind;
    NewPaths: TArray<string>;
  end;

  TLibraryWriteItemResult = record
    PlatformKeyName: string;
    PathKind: TLibraryPathKind;
    RegistryKeyPath: string;
    ValueName: string;
    BackupFileName: string;
    PreviousValue: string;
    ResultingValue: string;
    MergeResult: TPathMergeResult;
    Written: Boolean;
    SkippedReason: string;
  end;

  TLibraryWriteBatchResult = record
    Items: TArray<TLibraryWriteItemResult>;
    function AddedCount: Integer;
    function WrittenCount: Integer;
    function FailedCount: Integer;
    function PreviewText: string;
  end;

  TLibraryPathWriter = class
  private
    FRootKey: HKEY;
    FLibraryKeyPrefix: string;
    FBackupDirectory: string;
    FDryRun: Boolean;
    function RootKeyDisplayName: string;
    function FullPlatformKeyPath(const PlatformKeyName: string): string;
    function ReadStringValue(const KeyPath, ValueName: string;
      out ValueExists: Boolean; out Value: string): Boolean;
    function WriteStringValue(const KeyPath, ValueName, Value: string;
      out ErrorText: string): Boolean;
  public
    constructor Create(ARootKey: HKEY; const ALibraryKeyPrefix,
      ABackupDirectory: string);
    property DryRun: Boolean read FDryRun write FDryRun;
    property BackupDirectory: string read FBackupDirectory write FBackupDirectory;
    property LibraryKeyPrefix: string read FLibraryKeyPrefix;
    property RootKey: HKEY read FRootKey;
    function ValueNameFor(PathKind: TLibraryPathKind): string;
    function ExportValueToRegFile(const KeyPath, ValueName, Value,
      DestinationFileName: string): string;
    function ExportPlannedResultsToRegFiles(
      const BatchResult: TLibraryWriteBatchResult;
      const DestinationDirectory: string): TArray<string>;
    function ApplyRequests(const Requests: TArray<TLibraryWriteRequest>
      ): TLibraryWriteBatchResult;
  end;

function LibraryPathKindCaption(PathKind: TLibraryPathKind): string;
function DefaultBackupDirectory: string;
function ResolveWritableBackupDirectory: string;

implementation

function LibraryPathKindCaption(PathKind: TLibraryPathKind): string;
begin
  case PathKind of
    lpkSearchPath:
      Result := LibraryValueNameSearchPath;
    lpkBrowsingPath:
      Result := LibraryValueNameBrowsingPath;
  else
    Result := '';
  end;
end;

function DefaultBackupDirectory: string;
var
  LocalAppData: string;
begin
  LocalAppData := GetEnvironmentVariable('LOCALAPPDATA');
  if LocalAppData = '' then
    LocalAppData := TPath.GetHomePath;
  Result := TPath.Combine(TPath.Combine(LocalAppData, 'AddLib'), 'cadangan');
end;

function DirectoryAllowsWrite(const DirectoryPath: string): Boolean;
var
  ProbeFileName: string;
begin
  try
    if not TDirectory.Exists(DirectoryPath) then
      TDirectory.CreateDirectory(DirectoryPath);
    ProbeFileName := TPath.Combine(DirectoryPath,
      'addlib-probe-' + FormatDateTime('yyyymmddhhnnsszzz', Now) + '.tmp');
    TFile.WriteAllText(ProbeFileName, 'ok');
    TFile.Delete(ProbeFileName);
    Result := True;
  except
    Result := False;
  end;
end;

function ResolveWritableBackupDirectory: string;
var
  PreferredDirectory: string;
  BesideExecutableDirectory: string;
begin
  PreferredDirectory := DefaultBackupDirectory;
  if DirectoryAllowsWrite(PreferredDirectory) then
    Exit(PreferredDirectory);

  BesideExecutableDirectory := TPath.Combine(
    ExtractFilePath(ParamStr(0)), 'cadangan');
  if DirectoryAllowsWrite(BesideExecutableDirectory) then
    Exit(BesideExecutableDirectory);

  Result := PreferredDirectory;
end;

function EscapeRegFileString(const Value: string): string;
begin
  Result := StringReplace(Value, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
end;

function TLibraryWriteBatchResult.AddedCount: Integer;
var
  Item: TLibraryWriteItemResult;
begin
  Result := 0;
  for Item in Items do
    Inc(Result, Length(Item.MergeResult.PathsAdded));
end;

function TLibraryWriteBatchResult.WrittenCount: Integer;
var
  Item: TLibraryWriteItemResult;
begin
  Result := 0;
  for Item in Items do
    if Item.Written then
      Inc(Result);
end;

function TLibraryWriteBatchResult.FailedCount: Integer;
var
  Item: TLibraryWriteItemResult;
begin
  Result := 0;
  for Item in Items do
    if Item.SkippedReason <> '' then
      Inc(Result);
end;

function TLibraryWriteBatchResult.PreviewText: string;
var
  Builder: TStringBuilder;
  Item: TLibraryWriteItemResult;
  PathItem: string;
begin
  Builder := TStringBuilder.Create;
  try
    if Length(Items) = 0 then
    begin
      Builder.AppendLine('Tidak ada perubahan yang akan diterapkan.');
      Result := Builder.ToString;
      Exit;
    end;

    for Item in Items do
    begin
      Builder.AppendLine(Format('[%s] %s',
        [Item.PlatformKeyName, Item.ValueName]));
      Builder.AppendLine('  Kunci: ' + Item.RegistryKeyPath);
      if Item.SkippedReason <> '' then
        Builder.AppendLine('  Dilewati: ' + Item.SkippedReason)
      else
      begin
        if Length(Item.MergeResult.PathsSkippedAsDuplicate) > 0 then
        begin
          Builder.AppendLine('  Sudah ada (dilewati):');
          for PathItem in Item.MergeResult.PathsSkippedAsDuplicate do
            Builder.AppendLine('    ' + PathItem);
        end;
        if Length(Item.MergeResult.PathsAdded) > 0 then
        begin
          Builder.AppendLine('  Akan ditambah:');
          for PathItem in Item.MergeResult.PathsAdded do
            Builder.AppendLine('    ' + PathItem);
        end
        else
          Builder.AppendLine('  Tidak ada path baru.');
        if Item.BackupFileName <> '' then
          Builder.AppendLine('  Cadangan: ' + Item.BackupFileName);
        if Item.Written then
          Builder.AppendLine('  Status: sudah ditulis ke registry')
        else if Item.MergeResult.Changed then
          Builder.AppendLine('  Status: belum ditulis (pratinjau)')
        else
          Builder.AppendLine('  Status: tidak ada perubahan');
      end;
      Builder.AppendLine;
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

constructor TLibraryPathWriter.Create(ARootKey: HKEY; const ALibraryKeyPrefix,
  ABackupDirectory: string);
begin
  inherited Create;
  FRootKey := ARootKey;
  FLibraryKeyPrefix := ExcludeTrailingPathDelimiter(ALibraryKeyPrefix);
  FBackupDirectory := ABackupDirectory;
  FDryRun := False;
end;

function TLibraryPathWriter.RootKeyDisplayName: string;
begin
  if FRootKey = HKEY_CURRENT_USER then
    Result := 'HKEY_CURRENT_USER'
  else if FRootKey = HKEY_LOCAL_MACHINE then
    Result := 'HKEY_LOCAL_MACHINE'
  else
    Result := 'HKEY';
end;

function TLibraryPathWriter.FullPlatformKeyPath(const PlatformKeyName: string): string;
begin
  Result := FLibraryKeyPrefix + '\' + PlatformKeyName;
end;

function TLibraryPathWriter.ValueNameFor(PathKind: TLibraryPathKind): string;
begin
  Result := LibraryPathKindCaption(PathKind);
end;

function TLibraryPathWriter.ReadStringValue(const KeyPath, ValueName: string;
  out ValueExists: Boolean; out Value: string): Boolean;
var
  Registry: TRegistry;
begin
  Result := False;
  ValueExists := False;
  Value := '';
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := FRootKey;
    if not Registry.OpenKeyReadOnly(KeyPath) then
      Exit;
    Result := True;
    ValueExists := Registry.ValueExists(ValueName);
    if ValueExists then
      Value := Registry.ReadString(ValueName);
  finally
    Registry.Free;
  end;
end;

function TLibraryPathWriter.WriteStringValue(const KeyPath, ValueName, Value: string;
  out ErrorText: string): Boolean;
var
  Registry: TRegistry;
begin
  Result := False;
  ErrorText := '';
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := FRootKey;
    if not Registry.OpenKey(KeyPath, False) then
    begin
      ErrorText := Format(
        'Tidak dapat membuka kunci untuk ditulis: %s (kode %d: %s)',
        [KeyPath, Registry.LastError, SysErrorMessage(Registry.LastError)]);
      if (Registry.LastError = ERROR_ACCESS_DENIED) and
        CurrentProcessIsLowIntegrity then
        ErrorText := ErrorText + sLineBreak + LowIntegrityExplanation;
      Exit;
    end;
    try
      Registry.WriteString(ValueName, Value);
      Result := True;
    except
      on ErrorItem: Exception do
      begin
        ErrorText := ErrorItem.Message;
        if CurrentProcessIsLowIntegrity then
          ErrorText := ErrorText + sLineBreak + LowIntegrityExplanation;
      end;
    end;
  finally
    Registry.Free;
  end;
end;

function TLibraryPathWriter.ExportValueToRegFile(const KeyPath, ValueName, Value,
  DestinationFileName: string): string;
var
  Lines: TStringList;
  DirectoryName: string;
begin
  DirectoryName := ExtractFilePath(DestinationFileName);
  if (DirectoryName <> '') and (not TDirectory.Exists(DirectoryName)) then
    TDirectory.CreateDirectory(DirectoryName);

  Lines := TStringList.Create;
  try
    Lines.Add('Windows Registry Editor Version 5.00');
    Lines.Add('');
    Lines.Add(Format('[%s\%s]', [RootKeyDisplayName, KeyPath]));
    Lines.Add(Format('"%s"="%s"', [ValueName, EscapeRegFileString(Value)]));
    Lines.SaveToFile(DestinationFileName, TEncoding.Unicode);
  finally
    Lines.Free;
  end;
  Result := DestinationFileName;
end;

function TLibraryPathWriter.ApplyRequests(const Requests: TArray<TLibraryWriteRequest>
  ): TLibraryWriteBatchResult;
var
  RequestIndex: Integer;
  RequestItem: TLibraryWriteRequest;
  ItemResult: TLibraryWriteItemResult;
  ValueExists: Boolean;
  PreviousValue: string;
  KeyOpened: Boolean;
  TimeStamp: string;
  SafePlatform: string;
  SafeValue: string;
  BackupFileName: string;
  WriteError: string;
  Collected: TList<TLibraryWriteItemResult>;
begin
  Collected := TList<TLibraryWriteItemResult>.Create;
  try
    TimeStamp := FormatDateTime('yyyymmdd-hhnnss', Now);
    for RequestIndex := 0 to Length(Requests) - 1 do
    begin
      RequestItem := Requests[RequestIndex];
      ItemResult := Default(TLibraryWriteItemResult);
      ItemResult.PlatformKeyName := RequestItem.PlatformKeyName;
      ItemResult.PathKind := RequestItem.PathKind;
      ItemResult.ValueName := ValueNameFor(RequestItem.PathKind);
      ItemResult.RegistryKeyPath := FullPlatformKeyPath(RequestItem.PlatformKeyName);
      ItemResult.Written := False;

      KeyOpened := ReadStringValue(ItemResult.RegistryKeyPath, ItemResult.ValueName,
        ValueExists, PreviousValue);
      if not KeyOpened then
      begin
        ItemResult.SkippedReason := 'Kunci registry tidak ditemukan: ' +
          ItemResult.RegistryKeyPath;
        Collected.Add(ItemResult);
        Continue;
      end;
      if not ValueExists then
      begin
        ItemResult.SkippedReason := 'Nilai "' + ItemResult.ValueName +
          '" tidak ada pada kunci tersebut, tidak dibuat baru.';
        Collected.Add(ItemResult);
        Continue;
      end;

      ItemResult.PreviousValue := PreviousValue;
      ItemResult.MergeResult := MergeNewPaths(PreviousValue, RequestItem.NewPaths);
      ItemResult.ResultingValue := ItemResult.MergeResult.ResultingList;

      if not ItemResult.MergeResult.Changed then
      begin
        Collected.Add(ItemResult);
        Continue;
      end;

      SafePlatform := StringReplace(RequestItem.PlatformKeyName, ' ', '-',
        [rfReplaceAll]);
      SafeValue := StringReplace(ItemResult.ValueName, ' ', '', [rfReplaceAll]);
      BackupFileName := TPath.Combine(FBackupDirectory,
        Format('%s-%s-%s-%s.reg',
          [SafePlatform, SafeValue, TimeStamp, IntToStr(RequestIndex)]));

      if not FDryRun then
      begin
        try
          ItemResult.BackupFileName := ExportValueToRegFile(
            ItemResult.RegistryKeyPath, ItemResult.ValueName, PreviousValue,
            BackupFileName);
        except
          on ErrorItem: Exception do
          begin
            ItemResult.SkippedReason := 'Gagal membuat cadangan: ' + ErrorItem.Message;
            Collected.Add(ItemResult);
            Continue;
          end;
        end;

        if not WriteStringValue(ItemResult.RegistryKeyPath, ItemResult.ValueName,
          ItemResult.ResultingValue, WriteError) then
        begin
          ItemResult.SkippedReason := 'Gagal menulis registry: ' + WriteError;
          Collected.Add(ItemResult);
          Continue;
        end;
        ItemResult.Written := True;
      end
      else
        ItemResult.BackupFileName := BackupFileName;

      Collected.Add(ItemResult);
    end;
    Result.Items := Collected.ToArray;
  finally
    Collected.Free;
  end;
end;

function TLibraryPathWriter.ExportPlannedResultsToRegFiles(
  const BatchResult: TLibraryWriteBatchResult;
  const DestinationDirectory: string): TArray<string>;
var
  Item: TLibraryWriteItemResult;
  TimeStamp: string;
  SafePlatform: string;
  SafeValue: string;
  DestinationFileName: string;
  Collected: TList<string>;
begin
  Collected := TList<string>.Create;
  try
    if (DestinationDirectory <> '') and
      (not TDirectory.Exists(DestinationDirectory)) then
      TDirectory.CreateDirectory(DestinationDirectory);

    TimeStamp := FormatDateTime('yyyymmdd-hhnnss', Now);
    for Item in BatchResult.Items do
    begin
      if (not Item.MergeResult.Changed) or (Item.ResultingValue = '') then
        Continue;

      SafePlatform := StringReplace(Item.PlatformKeyName, ' ', '-',
        [rfReplaceAll]);
      SafeValue := StringReplace(Item.ValueName, ' ', '', [rfReplaceAll]);
      DestinationFileName := TPath.Combine(DestinationDirectory,
        Format('rencana-%s-%s-%s.reg',
          [SafePlatform, SafeValue, TimeStamp]));
      Collected.Add(ExportValueToRegFile(Item.RegistryKeyPath, Item.ValueName,
        Item.ResultingValue, DestinationFileName));
    end;
    Result := Collected.ToArray;
  finally
    Collected.Free;
  end;
end;

end.