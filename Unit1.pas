unit Unit1;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Variants,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Dialogs,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.CheckLst,
  Vcl.Buttons,
  AddLib.PathTools,
  AddLib.BdsInfo,
  AddLib.FolderScan,
  AddLib.RegistryWriter,
  AddLib.Integrity;

type
  TForm1 = class(TForm)
    PanelHeader: TPanel;
    LabelVersion: TLabel;
    ComboDelphiVersion: TComboBox;
    ButtonRefresh: TButton;
    LabelIdeWarning: TLabel;
    LabelIntegrityWarning: TLabel;
    LabelRegistryPath: TLabel;
    PanelFolder: TPanel;
    LabelRootFolder: TLabel;
    EditRootFolder: TEdit;
    ButtonBrowseFolder: TButton;
    CheckSourceFoldersOnly: TCheckBox;
    CheckIncludeRootFolder: TCheckBox;
    ButtonScanFolders: TButton;
    ButtonCheckAllFolders: TButton;
    ButtonUncheckAllFolders: TButton;
    TreeFolders: TTreeView;
    PanelActions: TPanel;
    PanelPlatform: TPanel;
    PanelPlatformButtons: TPanel;
    LabelPlatforms: TLabel;
    ListPlatforms: TCheckListBox;
    ButtonCheckAllPlatforms: TButton;
    ButtonUncheckAllPlatforms: TButton;
    CheckSearchPath: TCheckBox;
    CheckBrowsingPath: TCheckBox;
    LabelPreview: TLabel;
    MemoPreview: TMemo;
    PanelButtons: TPanel;
    ButtonPreview: TButton;
    ButtonWrite: TButton;
    ButtonExportReg: TButton;
    LabelLog: TLabel;
    MemoLog: TMemo;
    SplitterBottom: TSplitter;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ComboDelphiVersionChange(Sender: TObject);
    procedure ButtonBrowseFolderClick(Sender: TObject);
    procedure ButtonScanFoldersClick(Sender: TObject);
    procedure ButtonCheckAllFoldersClick(Sender: TObject);
    procedure ButtonUncheckAllFoldersClick(Sender: TObject);
    procedure ButtonCheckAllPlatformsClick(Sender: TObject);
    procedure ButtonUncheckAllPlatformsClick(Sender: TObject);
    procedure ButtonPreviewClick(Sender: TObject);
    procedure ButtonWriteClick(Sender: TObject);
    procedure ButtonExportRegClick(Sender: TObject);
    procedure TreeFoldersCheckStateChanged(Sender: TCustomTreeView;
      Node: TTreeNode; CheckState: TNodeCheckState);
  private
    FVersions: TArray<TBdsVersionInfo>;
    FCurrentPlatforms: TArray<TBdsPlatformInfo>;
    FUpdatingFolderChecks: Boolean;
    procedure AppendLog(const Text: string);
    procedure RefreshVersions;
    procedure RefreshIdeWarning;
    procedure RefreshIntegrityWarning;
    procedure LoadPlatformsForSelectedVersion;
    function SelectedVersionIndex: Integer;
    function SelectedVersion(out VersionInfo: TBdsVersionInfo): Boolean;
    function BrowseForFolder(out FolderPath: string): Boolean;
    procedure ClearFolderTree;
    procedure PopulateFolderTree(const Scanned: TScannedFolder);
    procedure AddScannedNodes(ParentNode: TTreeNode; FolderNode: TScannedFolder;
      const Options: TFolderScanOptions);
    procedure SetTreeCheckedRecursive(Node: TTreeNode; Checked: Boolean);
    procedure CollectCheckedFolders(Node: TTreeNode; FolderList: TStrings);
    function CheckedFolderPaths: TArray<string>;
    function CheckedPlatforms: TArray<TBdsPlatformInfo>;
    function BuildWriteRequests(out Requests: TArray<TLibraryWriteRequest>;
      out ErrorText: string): Boolean;
    function CreateWriterForSelectedVersion(DryRun: Boolean): TLibraryPathWriter;
    function BuildPreview(out BatchResult: TLibraryWriteBatchResult;
      out ErrorText: string): Boolean;
    function ConfirmWrite(const PreviewText: string;
      const RunningIdeList: TArray<TBdsProcessInfo>): Boolean;
  public
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

procedure TForm1.AppendLog(const Text: string);
begin
  MemoLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + Text);
end;

procedure TForm1.FormCreate(Sender: TObject);
begin
  FUpdatingFolderChecks := False;
  CheckSourceFoldersOnly.Checked := True;
  CheckIncludeRootFolder.Checked := True;
  CheckSearchPath.Checked := True;
  CheckBrowsingPath.Checked := True;
  RefreshVersions;
  RefreshIdeWarning;
  RefreshIntegrityWarning;
end;

procedure TForm1.FormDestroy(Sender: TObject);
begin
  ClearFolderTree;
end;

procedure TForm1.RefreshIdeWarning;
var
  Processes: TArray<TBdsProcessInfo>;
  ProcessInfo: TBdsProcessInfo;
  TextBuilder: TStringBuilder;
begin
  Processes := ListRunningBdsProcesses;
  if Length(Processes) = 0 then
  begin
    LabelIdeWarning.Visible := False;
    LabelIdeWarning.Caption := '';
    Exit;
  end;

  TextBuilder := TStringBuilder.Create;
  try
    TextBuilder.Append('Peringatan: IDE Delphi (bds.exe) sedang berjalan. ');
    TextBuilder.Append('Jika IDE ditutup, nilai Library Path di registry bisa ditimpa oleh IDE. ');
    TextBuilder.Append('Tutup IDE secara manual sebelum menulis, atau tulis lalu periksa ulang pengaturan Library di IDE. ');
    TextBuilder.Append('AddLib tidak akan mematikan proses IDE. Proses: ');
    for ProcessInfo in Processes do
    begin
      if ProcessInfo.ExecutablePath <> '' then
        TextBuilder.AppendFormat('PID %d (%s); ',
          [ProcessInfo.ProcessId, ProcessInfo.ExecutablePath])
      else
        TextBuilder.AppendFormat('PID %d; ', [ProcessInfo.ProcessId]);
    end;
    LabelIdeWarning.Caption := TextBuilder.ToString;
    LabelIdeWarning.Visible := True;
  finally
    TextBuilder.Free;
  end;
end;

procedure TForm1.RefreshIntegrityWarning;
begin
  if not CurrentProcessIsLowIntegrity then
  begin
    LabelIntegrityWarning.Visible := False;
    LabelIntegrityWarning.Caption := '';
    Exit;
  end;

  LabelIntegrityWarning.Caption :=
    'Peringatan: proses ini berintegritas Low, sehingga penulisan langsung ke HKCU akan ditolak (Access denied). ' +
    'Salin exe ke ' + SuggestedMediumCopyPath +
    ' dari Explorer/PowerShell, lalu jalankan salinan itu. ' +
    'Atau gunakan tombol "Simpan rencana ke .reg".';
  LabelIntegrityWarning.Visible := True;
  AppendLog('Integritas proses: ' + CurrentProcessIntegrityName +
    '. Berkas: ' + ParamStr(0));
end;

procedure TForm1.RefreshVersions;
var
  VersionInfo: TBdsVersionInfo;
  PreviousKey: string;
  Index: Integer;
  PreferredIndex: Integer;
begin
  PreviousKey := '';
  if SelectedVersion(VersionInfo) then
    PreviousKey := VersionInfo.BdsKeyName;

  ComboDelphiVersion.Items.BeginUpdate;
  try
    ComboDelphiVersion.Items.Clear;
    FVersions := DiscoverInstalledBdsVersions;
    PreferredIndex := -1;
    for Index := 0 to Length(FVersions) - 1 do
    begin
      ComboDelphiVersion.Items.Add(FVersions[Index].DisplayCaption);
      if (PreviousKey <> '') and SameText(FVersions[Index].BdsKeyName, PreviousKey) then
        PreferredIndex := Index
      else if (PreferredIndex < 0) and
        (FVersions[Index].IdeExecutablePath <> '') and
        TFile.Exists(FVersions[Index].IdeExecutablePath) then
        PreferredIndex := Index;
    end;
  finally
    ComboDelphiVersion.Items.EndUpdate;
  end;

  if Length(FVersions) = 0 then
  begin
    ComboDelphiVersion.ItemIndex := -1;
    LabelRegistryPath.Caption :=
      'Tidak ada versi RAD Studio / Delphi yang terdeteksi di registry.';
    ListPlatforms.Items.Clear;
    SetLength(FCurrentPlatforms, 0);
    AppendLog('Tidak ada versi BDS terpasang yang terdeteksi.');
    Exit;
  end;

  if PreferredIndex < 0 then
    PreferredIndex := 0;
  ComboDelphiVersion.ItemIndex := PreferredIndex;
  LoadPlatformsForSelectedVersion;
  AppendLog('Terdeteksi ' + IntToStr(Length(FVersions)) + ' versi BDS.');
end;

function TForm1.SelectedVersionIndex: Integer;
begin
  Result := ComboDelphiVersion.ItemIndex;
  if (Result < 0) or (Result >= Length(FVersions)) then
    Result := -1;
end;

function TForm1.SelectedVersion(out VersionInfo: TBdsVersionInfo): Boolean;
var
  Index: Integer;
begin
  Index := SelectedVersionIndex;
  Result := Index >= 0;
  if Result then
    VersionInfo := FVersions[Index]
  else
    VersionInfo := Default(TBdsVersionInfo);
end;

procedure TForm1.LoadPlatformsForSelectedVersion;
var
  VersionInfo: TBdsVersionInfo;
  Index: Integer;
  PlatformInfo: TBdsPlatformInfo;
begin
  ListPlatforms.Items.BeginUpdate;
  try
    ListPlatforms.Items.Clear;
    SetLength(FCurrentPlatforms, 0);
    if not SelectedVersion(VersionInfo) then
    begin
      LabelRegistryPath.Caption := 'Pilih versi Delphi terlebih dahulu.';
      Exit;
    end;

    FCurrentPlatforms := VersionInfo.Platforms;
    LabelRegistryPath.Caption := Format(
      'Registry: HKCU\%s    RootDir: %s    Berkas IDE: %s',
      [VersionInfo.LibraryKeyPath, VersionInfo.RootDirectory,
       VersionInfo.IdeFileVersion]);

    for Index := 0 to Length(FCurrentPlatforms) - 1 do
    begin
      PlatformInfo := FCurrentPlatforms[Index];
      ListPlatforms.Items.Add(PlatformInfo.DisplayCaption);
      ListPlatforms.Checked[Index] :=
        PlatformInfo.RegistryKeyName.ToUpper.StartsWith('WIN');
    end;
  finally
    ListPlatforms.Items.EndUpdate;
  end;
end;

procedure TForm1.ButtonRefreshClick(Sender: TObject);
begin
  RefreshVersions;
  RefreshIdeWarning;
  RefreshIntegrityWarning;
end;

procedure TForm1.ComboDelphiVersionChange(Sender: TObject);
begin
  LoadPlatformsForSelectedVersion;
end;

function TForm1.BrowseForFolder(out FolderPath: string): Boolean;
var
  Dialog: TFileOpenDialog;
begin
  FolderPath := '';
  Dialog := TFileOpenDialog.Create(nil);
  try
    Dialog.Title := 'Pilih folder akar library';
    Dialog.Options := [fdoPickFolders, fdoPathMustExist];
    if (EditRootFolder.Text <> '') and TDirectory.Exists(EditRootFolder.Text) then
      Dialog.DefaultFolder := EditRootFolder.Text;
    Result := Dialog.Execute;
    if Result then
      FolderPath := Dialog.FileName;
  finally
    Dialog.Free;
  end;
end;

procedure TForm1.ButtonBrowseFolderClick(Sender: TObject);
var
  FolderPath: string;
begin
  if BrowseForFolder(FolderPath) then
    EditRootFolder.Text := FolderPath;
end;

procedure TForm1.ClearFolderTree;
var
  Node: TTreeNode;
begin
  FUpdatingFolderChecks := True;
  try
    Node := TreeFolders.Items.GetFirstNode;
    while Node <> nil do
    begin
      if Node.Data <> nil then
      begin
        TObject(Node.Data).Free;
        Node.Data := nil;
      end;
      Node := Node.GetNext;
    end;
    TreeFolders.Items.Clear;
  finally
    FUpdatingFolderChecks := False;
  end;
end;

procedure TForm1.AddScannedNodes(ParentNode: TTreeNode; FolderNode: TScannedFolder;
  const Options: TFolderScanOptions);
var
  Node: TTreeNode;
  NodeData: TFolderNodeData;
  ChildFolder: TScannedFolder;
  ShouldCheck: Boolean;
begin
  NodeData := TFolderNodeData.Create;
  NodeData.FullPath := FolderNode.FullPath;
  NodeData.ContainsSourceFiles := FolderNode.ContainsSourceFiles;
  Node := TreeFolders.Items.AddChild(ParentNode, FolderNode.FolderName);
  Node.Data := NodeData;

  if ParentNode = nil then
    ShouldCheck := Options.IncludeRootFolder and
      ((not Options.SourceFoldersOnly) or FolderNode.ContainsSourceFiles)
  else if Options.SourceFoldersOnly then
    ShouldCheck := FolderNode.ContainsSourceFiles
  else
    ShouldCheck := True;

  Node.Checked := ShouldCheck;
  for ChildFolder in FolderNode.Children do
    AddScannedNodes(Node, ChildFolder, Options);
end;

procedure TForm1.PopulateFolderTree(const Scanned: TScannedFolder);
var
  Options: TFolderScanOptions;
begin
  ClearFolderTree;
  if Scanned = nil then
    Exit;
  Options.IncludeRootFolder := CheckIncludeRootFolder.Checked;
  Options.SourceFoldersOnly := CheckSourceFoldersOnly.Checked;
  FUpdatingFolderChecks := True;
  try
    AddScannedNodes(nil, Scanned, Options);
    if TreeFolders.Items.GetFirstNode <> nil then
      TreeFolders.Items.GetFirstNode.Expand(False);
  finally
    FUpdatingFolderChecks := False;
  end;
end;

procedure TForm1.ButtonScanFoldersClick(Sender: TObject);
var
  Options: TFolderScanOptions;
  Scanned: TScannedFolder;
  RootFolder: string;
begin
  RootFolder := Trim(EditRootFolder.Text);
  if (RootFolder = '') or (not TDirectory.Exists(RootFolder)) then
  begin
    MessageDlg('Folder akar tidak ditemukan. Pilih folder yang valid.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  Options.IncludeRootFolder := CheckIncludeRootFolder.Checked;
  Options.SourceFoldersOnly := CheckSourceFoldersOnly.Checked;
  Scanned := ScanFolderTree(RootFolder, Options);
  try
    if Scanned = nil then
    begin
      ClearFolderTree;
      AppendLog('Pindai selesai: tidak ada folder yang memenuhi filter.');
      MessageDlg('Tidak ada folder yang memenuhi filter pada lokasi tersebut.',
        mtInformation, [mbOK], 0);
      Exit;
    end;
    PopulateFolderTree(Scanned);
    AppendLog('Pindai selesai: ' + RootFolder);
  finally
    Scanned.Free;
  end;
end;

procedure TForm1.SetTreeCheckedRecursive(Node: TTreeNode; Checked: Boolean);
var
  ChildNode: TTreeNode;
begin
  if Node = nil then
    Exit;
  Node.Checked := Checked;
  ChildNode := Node.getFirstChild;
  while ChildNode <> nil do
  begin
    SetTreeCheckedRecursive(ChildNode, Checked);
    ChildNode := ChildNode.getNextSibling;
  end;
end;

procedure TForm1.ButtonCheckAllFoldersClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  FUpdatingFolderChecks := True;
  try
    Node := TreeFolders.Items.GetFirstNode;
    while Node <> nil do
    begin
      if Node.Parent = nil then
        SetTreeCheckedRecursive(Node, True);
      Node := Node.GetNext;
    end;
  finally
    FUpdatingFolderChecks := False;
  end;
end;

procedure TForm1.ButtonUncheckAllFoldersClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  FUpdatingFolderChecks := True;
  try
    Node := TreeFolders.Items.GetFirstNode;
    while Node <> nil do
    begin
      if Node.Parent = nil then
        SetTreeCheckedRecursive(Node, False);
      Node := Node.GetNext;
    end;
  finally
    FUpdatingFolderChecks := False;
  end;
end;

procedure TForm1.TreeFoldersCheckStateChanged(Sender: TCustomTreeView;
  Node: TTreeNode; CheckState: TNodeCheckState);
var
  ChildNode: TTreeNode;
begin
  if FUpdatingFolderChecks or (Node = nil) then
    Exit;
  FUpdatingFolderChecks := True;
  try
    ChildNode := Node.getFirstChild;
    while ChildNode <> nil do
    begin
      SetTreeCheckedRecursive(ChildNode, CheckState = ncsChecked);
      ChildNode := ChildNode.getNextSibling;
    end;
  finally
    FUpdatingFolderChecks := False;
  end;
end;

procedure TForm1.CollectCheckedFolders(Node: TTreeNode; FolderList: TStrings);
var
  ChildNode: TTreeNode;
  NodeData: TFolderNodeData;
begin
  if Node = nil then
    Exit;
  if Node.Checked and (Node.Data <> nil) then
  begin
    NodeData := TFolderNodeData(Node.Data);
    if NodeData.FullPath <> '' then
      FolderList.Add(NodeData.FullPath);
  end;
  ChildNode := Node.getFirstChild;
  while ChildNode <> nil do
  begin
    CollectCheckedFolders(ChildNode, FolderList);
    ChildNode := ChildNode.getNextSibling;
  end;
end;

function TForm1.CheckedFolderPaths: TArray<string>;
var
  FolderList: TStringList;
  Node: TTreeNode;
begin
  FolderList := TStringList.Create;
  try
    FolderList.Sorted := True;
    FolderList.Duplicates := dupIgnore;
    Node := TreeFolders.Items.GetFirstNode;
    while Node <> nil do
    begin
      if Node.Parent = nil then
        CollectCheckedFolders(Node, FolderList);
      Node := Node.GetNext;
    end;
    Result := FolderList.ToStringArray;
  finally
    FolderList.Free;
  end;
end;

function TForm1.CheckedPlatforms: TArray<TBdsPlatformInfo>;
var
  Index: Integer;
  Collected: TList<TBdsPlatformInfo>;
begin
  Collected := TList<TBdsPlatformInfo>.Create;
  try
    for Index := 0 to ListPlatforms.Count - 1 do
      if ListPlatforms.Checked[Index] and (Index < Length(FCurrentPlatforms)) then
        Collected.Add(FCurrentPlatforms[Index]);
    Result := Collected.ToArray;
  finally
    Collected.Free;
  end;
end;

procedure TForm1.ButtonCheckAllPlatformsClick(Sender: TObject);
var
  Index: Integer;
begin
  for Index := 0 to ListPlatforms.Count - 1 do
    ListPlatforms.Checked[Index] := True;
end;

procedure TForm1.ButtonUncheckAllPlatformsClick(Sender: TObject);
var
  Index: Integer;
begin
  for Index := 0 to ListPlatforms.Count - 1 do
    ListPlatforms.Checked[Index] := False;
end;

function TForm1.BuildWriteRequests(out Requests: TArray<TLibraryWriteRequest>;
  out ErrorText: string): Boolean;
var
  VersionInfo: TBdsVersionInfo;
  Platforms: TArray<TBdsPlatformInfo>;
  Folders: TArray<string>;
  PlatformInfo: TBdsPlatformInfo;
  Collected: TList<TLibraryWriteRequest>;
  RequestItem: TLibraryWriteRequest;
begin
  Result := False;
  ErrorText := '';
  SetLength(Requests, 0);

  if not SelectedVersion(VersionInfo) then
  begin
    ErrorText := 'Pilih versi Delphi / RAD Studio terlebih dahulu.';
    Exit;
  end;
  if not CheckSearchPath.Checked and not CheckBrowsingPath.Checked then
  begin
    ErrorText := 'Pilih setidaknya satu target: Search Path atau Browsing Path.';
    Exit;
  end;

  Platforms := CheckedPlatforms;
  if Length(Platforms) = 0 then
  begin
    ErrorText := 'Pilih setidaknya satu platform.';
    Exit;
  end;

  Folders := CheckedFolderPaths;
  if Length(Folders) = 0 then
  begin
    ErrorText := 'Pindai folder, lalu centang setidaknya satu folder yang akan ditambahkan.';
    Exit;
  end;

  Collected := TList<TLibraryWriteRequest>.Create;
  try
    for PlatformInfo in Platforms do
    begin
      if CheckSearchPath.Checked then
      begin
        RequestItem := Default(TLibraryWriteRequest);
        RequestItem.PlatformKeyName := PlatformInfo.RegistryKeyName;
        RequestItem.PathKind := lpkSearchPath;
        RequestItem.NewPaths := Folders;
        Collected.Add(RequestItem);
      end;
      if CheckBrowsingPath.Checked then
      begin
        RequestItem := Default(TLibraryWriteRequest);
        RequestItem.PlatformKeyName := PlatformInfo.RegistryKeyName;
        RequestItem.PathKind := lpkBrowsingPath;
        RequestItem.NewPaths := Folders;
        Collected.Add(RequestItem);
      end;
    end;
    Requests := Collected.ToArray;
    Result := Length(Requests) > 0;
  finally
    Collected.Free;
  end;
end;

function TForm1.CreateWriterForSelectedVersion(DryRun: Boolean): TLibraryPathWriter;
var
  VersionInfo: TBdsVersionInfo;
begin
  Result := nil;
  if not SelectedVersion(VersionInfo) then
    Exit;
  Result := TLibraryPathWriter.Create(HKEY_CURRENT_USER,
    VersionInfo.LibraryKeyPath, ResolveWritableBackupDirectory);
  Result.DryRun := DryRun;
end;

function TForm1.BuildPreview(out BatchResult: TLibraryWriteBatchResult;
  out ErrorText: string): Boolean;
var
  Requests: TArray<TLibraryWriteRequest>;
  Writer: TLibraryPathWriter;
  VersionInfo: TBdsVersionInfo;
  Builder: TStringBuilder;
begin
  Result := False;
  ErrorText := '';
  BatchResult := Default(TLibraryWriteBatchResult);
  if not BuildWriteRequests(Requests, ErrorText) then
    Exit;

  Writer := CreateWriterForSelectedVersion(True);
  if Writer = nil then
  begin
    ErrorText := 'Tidak dapat menyiapkan penulis registry.';
    Exit;
  end;
  try
    BatchResult := Writer.ApplyRequests(Requests);
    Builder := TStringBuilder.Create;
    try
      if SelectedVersion(VersionInfo) then
      begin
        Builder.AppendLine('Versi: ' + VersionInfo.DisplayCaption);
        Builder.AppendLine('Kunci library: HKCU\' + VersionInfo.LibraryKeyPath);
        Builder.AppendLine('Cadangan akan disimpan di: ' + ResolveWritableBackupDirectory);
        Builder.AppendLine;
      end;
      Builder.Append(BatchResult.PreviewText);
      MemoPreview.Text := Builder.ToString;
    finally
      Builder.Free;
    end;
    Result := True;
  finally
    Writer.Free;
  end;
end;

procedure TForm1.ButtonPreviewClick(Sender: TObject);
var
  BatchResult: TLibraryWriteBatchResult;
  ErrorText: string;
begin
  RefreshIdeWarning;
  if not BuildPreview(BatchResult, ErrorText) then
  begin
    MemoPreview.Text := ErrorText;
    MessageDlg(ErrorText, mtWarning, [mbOK], 0);
    Exit;
  end;
  AppendLog('Pratinjau selesai. Path baru: ' + IntToStr(BatchResult.AddedCount) +
    ', dilewati/tidak dapat ditulis: ' + IntToStr(BatchResult.FailedCount));
end;

function TForm1.ConfirmWrite(const PreviewText: string;
  const RunningIdeList: TArray<TBdsProcessInfo>): Boolean;
var
  MessageText: string;
begin
  MessageText := 'Nilai lama akan dicadangkan ke berkas .reg, lalu path baru akan ditulis ke registry pengguna (HKCU).' +
    sLineBreak + sLineBreak;
  if Length(RunningIdeList) > 0 then
    MessageText := MessageText +
      'IDE Delphi (bds.exe) sedang berjalan. Menutup IDE nanti dapat menimpa nilai registry. ' +
      'AddLib tidak akan mematikan IDE. Lanjutkan penulisan?' +
      sLineBreak + sLineBreak
  else
    MessageText := MessageText + 'Lanjutkan penulisan ke registry Delphi?' +
      sLineBreak + sLineBreak;

  Result := MessageDlg(MessageText + 'Periksa pratinjau di jendela utama sebelum menekan OK.',
    mtConfirmation, [mbOK, mbCancel], 0) = mrOk;
end;

procedure TForm1.ButtonWriteClick(Sender: TObject);
var
  PreviewResult: TLibraryWriteBatchResult;
  ErrorText: string;
  Requests: TArray<TLibraryWriteRequest>;
  Writer: TLibraryPathWriter;
  WriteResult: TLibraryWriteBatchResult;
  RunningIde: TArray<TBdsProcessInfo>;
begin
  RefreshIdeWarning;
  if not BuildPreview(PreviewResult, ErrorText) then
  begin
    MemoPreview.Text := ErrorText;
    MessageDlg(ErrorText, mtWarning, [mbOK], 0);
    Exit;
  end;

  if PreviewResult.AddedCount = 0 then
  begin
    MessageDlg('Tidak ada path baru yang akan ditambahkan. Semua path sudah ada atau dilewati.',
      mtInformation, [mbOK], 0);
    Exit;
  end;

  if CurrentProcessIsLowIntegrity then
  begin
    AppendLog('Penulisan langsung ke HKCU dibatalkan karena proses berintegritas Low.');
    if MessageDlg(LowIntegrityExplanation + sLineBreak + sLineBreak +
      'Simpan hasil rencana ke berkas .reg sekarang?',
      mtWarning, [mbYes, mbNo], 0) = mrYes then
      ButtonExportRegClick(Sender);
    Exit;
  end;

  RunningIde := ListRunningBdsProcesses;
  if not ConfirmWrite(MemoPreview.Text, RunningIde) then
  begin
    AppendLog('Penulisan dibatalkan.');
    Exit;
  end;

  if not BuildWriteRequests(Requests, ErrorText) then
  begin
    MessageDlg(ErrorText, mtWarning, [mbOK], 0);
    Exit;
  end;

  Writer := CreateWriterForSelectedVersion(False);
  try
    WriteResult := Writer.ApplyRequests(Requests);
    MemoPreview.Text := WriteResult.PreviewText;
    AppendLog(Format(
      'Penulisan selesai. Ditulis: %d, path baru: %d, dilewati/gagal: %d. Cadangan: %s',
      [WriteResult.WrittenCount, WriteResult.AddedCount, WriteResult.FailedCount,
       ResolveWritableBackupDirectory]));
    if WriteResult.FailedCount > 0 then
      MessageDlg('Penulisan selesai dengan peringatan. Periksa log dan pratinjau.',
        mtWarning, [mbOK], 0)
    else
      MessageDlg('Penulisan selesai. Nilai lama sudah dicadangkan ke ' +
        ResolveWritableBackupDirectory, mtInformation, [mbOK], 0);
  finally
    Writer.Free;
  end;
end;

procedure TForm1.ButtonExportRegClick(Sender: TObject);
var
  BatchResult: TLibraryWriteBatchResult;
  ErrorText: string;
  Writer: TLibraryPathWriter;
  ExportedFiles: TArray<string>;
  ExportedFile: string;
  DestinationDirectory: string;
begin
  if not BuildPreview(BatchResult, ErrorText) then
  begin
    MemoPreview.Text := ErrorText;
    MessageDlg(ErrorText, mtWarning, [mbOK], 0);
    Exit;
  end;

  if BatchResult.AddedCount = 0 then
  begin
    MessageDlg('Tidak ada path baru yang akan disimpan ke berkas .reg.',
      mtInformation, [mbOK], 0);
    Exit;
  end;

  Writer := CreateWriterForSelectedVersion(True);
  if Writer = nil then
  begin
    MessageDlg('Tidak dapat menyiapkan ekspor berkas .reg.', mtWarning, [mbOK], 0);
    Exit;
  end;
  try
    DestinationDirectory := ResolveWritableBackupDirectory;
    ExportedFiles := Writer.ExportPlannedResultsToRegFiles(BatchResult,
      DestinationDirectory);
    if Length(ExportedFiles) = 0 then
    begin
      AppendLog('Tidak ada berkas rencana .reg yang dibuat.');
      MessageDlg('Tidak ada berkas rencana .reg yang dibuat.',
        mtInformation, [mbOK], 0);
      Exit;
    end;

    AppendLog('Berkas rencana .reg disimpan di: ' + DestinationDirectory);
    for ExportedFile in ExportedFiles do
      AppendLog('  ' + ExportedFile);
    MessageDlg(
      'Hasil rencana disimpan ke berkas .reg di:' + sLineBreak +
      DestinationDirectory + sLineBreak + sLineBreak +
      'Berkas ini berisi nilai library path yang sudah digabung. ' +
      'Impor hanya jika Bapak ingin menerapkannya. ' +
      'Registry Delphi tidak diubah oleh tombol ini.',
      mtInformation, [mbOK], 0);
  finally
    Writer.Free;
  end;
end;

end.