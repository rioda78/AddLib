program AddLib;

uses
  Vcl.Forms,
  System.SysUtils,
  Unit1 in 'Unit1.pas' {Form1},
  AddLib.PathTools in 'AddLib.PathTools.pas',
  AddLib.BdsInfo in 'AddLib.BdsInfo.pas',
  AddLib.FolderScan in 'AddLib.FolderScan.pas',
  AddLib.RegistryWriter in 'AddLib.RegistryWriter.pas',
  AddLib.SelfTest in 'AddLib.SelfTest.pas',
  AddLib.Integrity in 'AddLib.Integrity.pas';

{$R *.res}

begin
  if (ParamCount >= 1) and SameText(ParamStr(1), '--uji') then
  begin
    ExitCode := RunAddLibSelfTest;
    Halt(ExitCode);
  end;

  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
