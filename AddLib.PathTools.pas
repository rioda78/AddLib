unit AddLib.PathTools;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils;

type
  TPathMergeResult = record
    ResultingList: string;
    PathsAdded: TArray<string>;
    PathsSkippedAsDuplicate: TArray<string>;
    PathsSkippedAsEmpty: Integer;
    Changed: Boolean;
  end;

function LooksLikeMacroPath(const InputPath: string): Boolean;
function NormalizeLibraryPath(const InputPath: string): string;
function PathsReferToSameLocation(const LeftPath, RightPath: string): Boolean;
function PathAlreadyInList(const PathList, CandidatePath: string): Boolean;
function SplitPathList(const PathList: string): TArray<string>;
function JoinPathList(const Paths: TArray<string>): string;
function MergeNewPaths(const ExistingList: string;
  const NewPaths: TArray<string>): TPathMergeResult;

implementation

function LooksLikeMacroPath(const InputPath: string): Boolean;
begin
  Result := Pos('$(', InputPath) > 0;
end;

function NormalizeLibraryPath(const InputPath: string): string;
var
  TrimmedPath: string;
begin
  TrimmedPath := Trim(InputPath);
  if TrimmedPath = '' then
    Exit('');

  if LooksLikeMacroPath(TrimmedPath) then
    Exit(ExcludeTrailingPathDelimiter(TrimmedPath));

  try
    Result := ExcludeTrailingPathDelimiter(TPath.GetFullPath(TrimmedPath));
  except
    Result := ExcludeTrailingPathDelimiter(TrimmedPath);
  end;
end;

function PathsReferToSameLocation(const LeftPath, RightPath: string): Boolean;
var
  NormalizedLeft: string;
  NormalizedRight: string;
begin
  NormalizedLeft := NormalizeLibraryPath(LeftPath);
  NormalizedRight := NormalizeLibraryPath(RightPath);
  if (NormalizedLeft = '') or (NormalizedRight = '') then
    Exit(False);
  Result := SameText(NormalizedLeft, NormalizedRight);
end;

function SplitPathList(const PathList: string): TArray<string>;
var
  Segments: TStringList;
  Index: Integer;
  Segment: string;
  Collected: TList<string>;
begin
  Collected := TList<string>.Create;
  Segments := TStringList.Create;
  try
    Segments.Delimiter := ';';
    Segments.StrictDelimiter := True;
    Segments.DelimitedText := PathList;
    for Index := 0 to Segments.Count - 1 do
    begin
      Segment := Trim(Segments[Index]);
      if Segment <> '' then
        Collected.Add(Segment);
    end;
    Result := Collected.ToArray;
  finally
    Segments.Free;
    Collected.Free;
  end;
end;

function JoinPathList(const Paths: TArray<string>): string;
var
  Builder: TStringBuilder;
  Index: Integer;
  Segment: string;
  Written: Boolean;
begin
  Builder := TStringBuilder.Create;
  try
    Written := False;
    for Index := 0 to Length(Paths) - 1 do
    begin
      Segment := Trim(Paths[Index]);
      if Segment = '' then
        Continue;
      if Written then
        Builder.Append(';');
      Builder.Append(Segment);
      Written := True;
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function PathAlreadyInList(const PathList, CandidatePath: string): Boolean;
var
  ExistingPath: string;
begin
  Result := False;
  for ExistingPath in SplitPathList(PathList) do
    if PathsReferToSameLocation(ExistingPath, CandidatePath) then
      Exit(True);
end;

function MergeNewPaths(const ExistingList: string;
  const NewPaths: TArray<string>): TPathMergeResult;
var
  Combined: TList<string>;
  Added: TList<string>;
  Duplicates: TList<string>;
  ExistingPath: string;
  CandidatePath: string;
  NormalizedCandidate: string;
  AlreadyPresent: Boolean;
  ExistingItem: string;
begin
  Combined := TList<string>.Create;
  Added := TList<string>.Create;
  Duplicates := TList<string>.Create;
  try
    Result.PathsSkippedAsEmpty := 0;

    for ExistingPath in SplitPathList(ExistingList) do
      Combined.Add(ExistingPath);

    for CandidatePath in NewPaths do
    begin
      NormalizedCandidate := NormalizeLibraryPath(CandidatePath);
      if NormalizedCandidate = '' then
      begin
        Inc(Result.PathsSkippedAsEmpty);
        Continue;
      end;

      AlreadyPresent := False;
      for ExistingItem in Combined do
      begin
        if PathsReferToSameLocation(ExistingItem, NormalizedCandidate) then
        begin
          AlreadyPresent := True;
          Break;
        end;
      end;

      if AlreadyPresent then
        Duplicates.Add(NormalizedCandidate)
      else
      begin
        Combined.Add(NormalizedCandidate);
        Added.Add(NormalizedCandidate);
      end;
    end;

    Result.ResultingList := JoinPathList(Combined.ToArray);
    Result.PathsAdded := Added.ToArray;
    Result.PathsSkippedAsDuplicate := Duplicates.ToArray;
    Result.Changed := Length(Result.PathsAdded) > 0;
  finally
    Combined.Free;
    Added.Free;
    Duplicates.Free;
  end;
end;

end.
