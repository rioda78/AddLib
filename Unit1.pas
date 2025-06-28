unit Unit1;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Mask, system.Win.Registry,
  Winapi.ShellAPI;

type
  TForm1 = class(TForm)
    rgversi: TRadioGroup;
    Panel1: TPanel;
    edalamat: TLabeledEdit;
    mlog: TMemo;
    btnscan: TButton;
    mfolder: TMemo;
    Label1: TLabel;
    rgplatform: TRadioGroup;
    btnadd: TButton;
    procedure btnscanClick(Sender: TObject);
    procedure btnaddClick(Sender: TObject);
  private
  function IsRunningAsAdmin: Boolean;
  function GetBDSVersion(const DelphiVersion: string): string;
  function PathExistsInList(const PathList, NewPath: string): Boolean;
  procedure RelaunchAsAdmin;
  procedure AddLine(nama:string);
  procedure ScanFoldersOnly(const RootDir: string; const FolderList: TStrings);
  procedure AddToLibraryPath(const DelphiVersion, Platform, NewPath: string);
  public

  end;

var
  Form1: TForm1;

implementation

uses System.IOUtils;

{$R *.dfm}

{ TForm1 }

procedure TForm1.AddLine(nama: string);
begin
mfolder.Lines.Add(nama);
end;

procedure TForm1.AddToLibraryPath(const DelphiVersion, Platform, NewPath: string);
const
  // Misalnya: '21.0' untuk Delphi 10.4 Sydney, '22.0' untuk Delphi 11 Alexandria, dst.
  // 23.00 untuk delphi 12.3
  DelphiRootKey = 'Software\Embarcadero\BDS\%s';
  PlatformKey = '\Library\%s';
var
  Reg: TRegistry;
  FullKey, BDSVersion, CurrentPath: string;
begin
  BDSVersion := GetBDSVersion(DelphiVersion);
  FullKey := Format(DelphiRootKey, [BDSVersion]) + Format(PlatformKey, [Platform]);

  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey(FullKey, False) then
    begin
      CurrentPath := Reg.ReadString('Search Path');
      if not PathExistsInList(CurrentPath, NewPath) then
      begin
        if CurrentPath <> '' then
          CurrentPath := CurrentPath + ';' + NewPath
        else
          CurrentPath := NewPath;

        Reg.WriteString('Search Path', CurrentPath);
        mlog.Lines.Add('✔ Library path updated for Delphi ' + DelphiVersion + ' [' + Platform + ']');
      end
      else
        mlog.Lines.Add('⚠ Path already exists in Library Path.');
    end
    else
      mlog.Lines.Add('❌ Delphi registry key not found: ' + FullKey);
  finally
    Reg.Free;
  end;

end;

procedure TForm1.btnaddClick(Sender: TObject);
var
  i: Integer;
  Path, DelphiVersion, PlatformVersi: string;
begin

    if not IsRunningAsAdmin then
  begin
    RelaunchAsAdmin; // akan prompt UAC & relaunch
    Exit;
  end;

  DelphiVersion := rgversi.Items[rgversi.ItemIndex];
  platformVersi := rgplatform.Items[rgplatform.ItemIndex];
  mlog.Lines.Add('delphi versi '+ DelphiVersion);
  mlog.Lines.Add('platform versi '+ PlatformVersi);

  for i := 0 to mfolder.Lines.Count - 1 do
  begin
    Path := Trim(mfolder.Lines[i]);
    if (Path <> '') and DirectoryExists(Path) then
    begin
      AddToLibraryPath(DelphiVersion, PlatformVersi, Path);
    end;
  end;

end;

procedure TForm1.btnscanClick(Sender: TObject);
var
  FolderList: TStringList;
begin
 FolderList := TStringList.Create;
  try
   ScanFoldersOnly(edalamat.Text, FolderList);
   mfolder.Lines := FolderList;
  finally
    FolderList.Free;
  end;
end;


function TForm1.GetBDSVersion(const DelphiVersion: string): string;
begin
  if DelphiVersion = '10.3' then
    Result := '20.0'
  else if DelphiVersion = '10.4' then
    Result := '21.0'
  else if DelphiVersion = '11' then
    Result := '22.0'
  else if DelphiVersion = '12' then
    Result := '23.0'
  else
    raise Exception.Create('Unsupported Delphi version: ' + DelphiVersion);

end;

function TForm1.IsRunningAsAdmin: Boolean;
var
  Token: THandle;
  Elevation: TOKEN_ELEVATION;
  ReturnLength: DWORD;
begin
  Result := False;
  if OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then
  try
    if GetTokenInformation(Token, TokenElevation, @Elevation, SizeOf(Elevation), ReturnLength) then
      Result := Elevation.TokenIsElevated <> 0;
  finally
    CloseHandle(Token);
  end;
end;

function TForm1.PathExistsInList(const PathList, NewPath: string): Boolean;
var
  SL: TStringList;
  i: Integer;
begin
  Result := False;
  SL := TStringList.Create;
  try
    SL.Delimiter := ';';
    SL.StrictDelimiter := True;
    SL.DelimitedText := PathList;

    for i := 0 to SL.Count - 1 do
    begin
      if SameText(ExcludeTrailingPathDelimiter(SL[i]), ExcludeTrailingPathDelimiter(NewPath)) then
        Exit(True);
    end;
  finally
    SL.Free;
  end;

end;



procedure TForm1.RelaunchAsAdmin;
var
  SEI: TShellExecuteInfo;
begin
  ZeroMemory(@SEI, SizeOf(SEI));
  SEI.cbSize := SizeOf(TShellExecuteInfo);
  SEI.fMask := SEE_MASK_NOCLOSEPROCESS;
  SEI.Wnd := 0;
  SEI.lpVerb := 'runas'; // <- penting
  SEI.lpFile := PChar(ParamStr(0)); // file .exe yang sama
  SEI.lpParameters := PChar(''); // bisa isi argumen jika perlu
  SEI.nShow := SW_SHOWNORMAL;

  if not ShellExecuteEx(@SEI) then
    RaiseLastOSError
  else
    Halt; // Tutup instance saat ini
end;

procedure TForm1.ScanFoldersOnly(const RootDir: string; const FolderList: TStrings);
var
  SR: TSearchRec;
  FullPath: string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(RootDir) + '*', faDirectory, SR) = 0 then
  begin
    repeat
      // Abaikan . dan .. serta folder tersembunyi atau nama yang diawali titik
      if (SR.Name <> '.') and (SR.Name <> '..') and
         ((SR.Attr and faDirectory) = faDirectory) and
         ((SR.Attr and faHidden) = 0) and
         ((SR.Attr and faSysFile) = 0) and
         (SR.Name[1] <> '.') then
      begin
        FullPath := IncludeTrailingPathDelimiter(RootDir) + SR.Name;
        if DirectoryExists(FullPath) then
        begin
          FolderList.Add(FullPath);
          // Rekursif
          ScanFoldersOnly(FullPath, FolderList);
        end;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
end;

end.
