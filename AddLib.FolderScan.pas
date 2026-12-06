unit AddLib.FolderScan;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils;

type
  TFolderNodeData = class
  public
    FullPath: string;
    ContainsSourceFiles: Boolean;
    destructor Destroy; override;
  end;

  TScannedFolder = class
  public
    FullPath: string;
    FolderName: string;
    ContainsSourceFiles: Boolean;
    Children: TObjectList<TScannedFolder>;
    constructor Create;
    destructor Destroy; override;
    function HasSourceInTree: Boolean;
  end;

  TFolderScanOptions = record
    IncludeRootFolder: Boolean;
    SourceFoldersOnly: Boolean;
  end;

function FolderContainsSourceFiles(const FolderPath: string): Boolean;
function ScanFolderTree(const RootFolder: string;
  const Options: TFolderScanOptions): TScannedFolder;
function ShouldSkipFolderName(const FolderName: string): Boolean;

implementation

{ SYMBOL_PLATFORM OFF}

const
  SourceExtensions: array[0..2] of string = ('.pas', '.inc', '.dcu');

destructor TFolderNodeData.Destroy;
begin
  inherited Destroy;
end;

constructor TScannedFolder.Create;
begin
  inherited Create;
  Children := TObjectList<TScannedFolder>.Create(True);
end;

destructor TScannedFolder.Destroy;
begin
  Children.Free;
  inherited Destroy;
end;

function TScannedFolder.HasSourceInTree: Boolean;
var
  ChildFolder: TScannedFolder;
begin
  if ContainsSourceFiles then
    Exit(True);
  for ChildFolder in Children do
    if ChildFolder.HasSourceInTree then
      Exit(True);
  Result := False;
end;

function ShouldSkipFolderName(const FolderName: string): Boolean;
begin
  Result :=
    (FolderName = '') or
    (FolderName = '.') or
    (FolderName = '..') or
    FolderName.StartsWith('.') or
    SameText(FolderName, '__history') or
    SameText(FolderName, '__recovery');
end;

function FolderContainsSourceFiles(const FolderPath: string): Boolean;
var
  FileName: string;
  Extension: string;
  Index: Integer;
begin
  Result := False;
  if not TDirectory.Exists(FolderPath) then
    Exit;

  for FileName in TDirectory.GetFiles(FolderPath, '*.*') do
  begin
    Extension := ExtractFileExt(FileName);
    for Index := Low(SourceExtensions) to High(SourceExtensions) do
      if SameText(Extension, SourceExtensions[Index]) then
        Exit(True);
  end;
end;

function BuildFolderNode(const FolderPath: string): TScannedFolder;
var
  SubFolderPath: string;
  SubFolderName: string;
  ChildNode: TScannedFolder;
  Attributes: Word;
begin
  Result := TScannedFolder.Create;
  Result.FullPath := ExcludeTrailingPathDelimiter(FolderPath);
  Result.FolderName := ExtractFileName(Result.FullPath);
  if Result.FolderName = '' then
    Result.FolderName := Result.FullPath;
  Result.ContainsSourceFiles := FolderContainsSourceFiles(Result.FullPath);

  if not TDirectory.Exists(Result.FullPath) then
    Exit;

  for SubFolderPath in TDirectory.GetDirectories(Result.FullPath) do
  begin
    SubFolderName := ExtractFileName(SubFolderPath);
    if ShouldSkipFolderName(SubFolderName) then
      Continue;
    try
      Attributes := FileGetAttr(SubFolderPath);
      if (Attributes <> $FFFF) and
        (((Attributes and faHidden) <> 0) or
         ((Attributes and faSysFile) <> 0)) then
        Continue;
      ChildNode := BuildFolderNode(SubFolderPath);
      Result.Children.Add(ChildNode);
    except
      Continue;
    end;
  end;
end;

procedure RemoveFoldersWithoutSource(FolderNode: TScannedFolder);
var
  Index: Integer;
begin
  if FolderNode = nil then
    Exit;

  Index := FolderNode.Children.Count - 1;
  while Index >= 0 do
  begin
    RemoveFoldersWithoutSource(FolderNode.Children[Index]);
    if not FolderNode.Children[Index].HasSourceInTree then
      FolderNode.Children.Delete(Index);
    Dec(Index);
  end;
end;

function ScanFolderTree(const RootFolder: string;
  const Options: TFolderScanOptions): TScannedFolder;
var
  NormalizedRoot: string;
begin
  NormalizedRoot := ExcludeTrailingPathDelimiter(Trim(RootFolder));
  if (NormalizedRoot = '') or (not TDirectory.Exists(NormalizedRoot)) then
    Exit(nil);

  Result := BuildFolderNode(NormalizedRoot);
  if Options.SourceFoldersOnly then
  begin
    RemoveFoldersWithoutSource(Result);
    if not Result.HasSourceInTree then
    begin
      Result.Free;
      Result := nil;
    end;
  end;
end;

end.
