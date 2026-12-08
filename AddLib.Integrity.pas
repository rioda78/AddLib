unit AddLib.Integrity;

interface

function TryGetCurrentProcessIntegrityRid(out IntegrityRid: Cardinal): Boolean;
function CurrentProcessIntegrityName: string;
function CurrentProcessIsLowIntegrity: Boolean;
function LowIntegrityExplanation: string;
function SuggestedMediumCopyPath: string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows;

const
  SecurityMandatoryLowRid = $00001000;
  SecurityMandatoryMediumRid = $00002000;
  SecurityMandatoryHighRid = $00003000;
  SecurityMandatorySystemRid = $00004000;

type
  TTokenMandatoryLabel = record
    LabelSid: TSIDAndAttributes;
  end;
  PTokenMandatoryLabel = ^TTokenMandatoryLabel;

function TryGetCurrentProcessIntegrityRid(out IntegrityRid: Cardinal): Boolean;
var
  TokenHandle: THandle;
  LengthNeeded: DWORD;
  Buffer: Pointer;
  MandatoryLabel: PTokenMandatoryLabel;
  SubAuthorityCount: PUCHAR;
begin
  Result := False;
  IntegrityRid := 0;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, TokenHandle) then
    Exit;
  try
    LengthNeeded := 0;
    GetTokenInformation(TokenHandle, TokenIntegrityLevel, nil, 0, LengthNeeded);
    if LengthNeeded = 0 then
      Exit;

    GetMem(Buffer, LengthNeeded);
    try
      if not GetTokenInformation(TokenHandle, TokenIntegrityLevel, Buffer,
        LengthNeeded, LengthNeeded) then
        Exit;

      MandatoryLabel := PTokenMandatoryLabel(Buffer);
      if MandatoryLabel.LabelSid.Sid = nil then
        Exit;

      SubAuthorityCount := GetSidSubAuthorityCount(MandatoryLabel.LabelSid.Sid);
      if (SubAuthorityCount = nil) or (SubAuthorityCount^ = 0) then
        Exit;

      IntegrityRid := GetSidSubAuthority(MandatoryLabel.LabelSid.Sid,
        SubAuthorityCount^ - 1)^;
      Result := True;
    finally
      FreeMem(Buffer);
    end;
  finally
    CloseHandle(TokenHandle);
  end;
end;

function CurrentProcessIntegrityName: string;
var
  IntegrityRid: Cardinal;
begin
  if not TryGetCurrentProcessIntegrityRid(IntegrityRid) then
    Exit('tidak diketahui');

  if IntegrityRid < SecurityMandatoryLowRid then
    Result := 'Untrusted'
  else if IntegrityRid < SecurityMandatoryMediumRid then
    Result := 'Low'
  else if IntegrityRid < SecurityMandatoryHighRid then
    Result := 'Medium'
  else if IntegrityRid < SecurityMandatorySystemRid then
    Result := 'High'
  else
    Result := 'System';
end;

function CurrentProcessIsLowIntegrity: Boolean;
var
  IntegrityRid: Cardinal;
begin
  Result := TryGetCurrentProcessIntegrityRid(IntegrityRid) and
    (IntegrityRid >= SecurityMandatoryLowRid) and
    (IntegrityRid < SecurityMandatoryMediumRid);
end;

function SuggestedMediumCopyPath: string;
var
  LocalAppData: string;
begin
  LocalAppData := GetEnvironmentVariable('LOCALAPPDATA');
  if LocalAppData = '' then
    LocalAppData := TPath.GetHomePath;
  Result := TPath.Combine(TPath.Combine(LocalAppData, 'AddLib'),
    ExtractFileName(ParamStr(0)));
end;

function LowIntegrityExplanation: string;
begin
  Result :=
    'Proses AddLib ini berjalan dengan integritas ' +
    CurrentProcessIntegrityName + '.' + sLineBreak +
    'Berkas yang dijalankan: ' + ParamStr(0) + sLineBreak +
    'Folder E:\proyek memiliki label Mandatory Label Low, dan berkas exe di dalamnya ' +
    'mewarisi label itu. Proses dengan integritas Low tidak dapat menulis ke registry ' +
    'pengguna (HKCU) yang berintegritas Medium.' + sLineBreak + sLineBreak +
    'Solusi: dari Explorer atau PowerShell, salin exe ini ke folder yang tidak berlabel Low, ' +
    'misalnya:' + sLineBreak +
    SuggestedMediumCopyPath + sLineBreak +
    'lalu jalankan salinan tersebut. AddLib tidak mengubah label integritas E:\proyek.' +
    sLineBreak + sLineBreak +
    'Alternatif dari proses Low ini: simpan hasil rencana ke berkas .reg di folder yang ' +
    'dapat ditulis, lalu impor berkas itu dengan regedit.';
end;

end.
