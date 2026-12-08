program AddLibUji;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Win.Registry,
  Winapi.Windows,
  AddLib.PathTools in 'AddLib.PathTools.pas',
  AddLib.BdsInfo in 'AddLib.BdsInfo.pas',
  AddLib.FolderScan in 'AddLib.FolderScan.pas',
  AddLib.RegistryWriter in 'AddLib.RegistryWriter.pas',
  AddLib.SelfTest in 'AddLib.SelfTest.pas',
  AddLib.Integrity in 'AddLib.Integrity.pas';

begin
  try
    ExitCode := RunAddLibSelfTest;
  except
    on ErrorItem: Exception do
    begin
      WriteLn('EXCEPTION: ' + ErrorItem.Message);
      ExitCode := 2;
    end;
  end;
end.