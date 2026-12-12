program DesktopIconKeeper;

{ Tray-applicatie die per schermconfiguratie de posities van de bureaublad-
  iconen onthoudt en ze terugzet zodra die configuratie terugkomt. }

{$R 'DesktopIconKeeper.Version.res' 'DesktopIconKeeper.Version.rc'}

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  IconKeeper.Core.Autostart in 'src\core\IconKeeper.Core.Autostart.pas',
  IconKeeper.Core.DesktopShell in 'src\core\IconKeeper.Core.DesktopShell.pas',
  IconKeeper.Core.DisplayConfig in 'src\core\IconKeeper.Core.DisplayConfig.pas',
  IconKeeper.Core.Engine in 'src\core\IconKeeper.Core.Engine.pas',
  IconKeeper.Core.Lang in 'src\core\IconKeeper.Core.Lang.pas',
  IconKeeper.Core.Log in 'src\core\IconKeeper.Core.Log.pas',
  IconKeeper.Core.UpdateCheck in 'src\core\IconKeeper.Core.UpdateCheck.pas',
  IconKeeper.Data.Files in 'src\data\IconKeeper.Data.Files.pas',
  IconKeeper.Data.Layouts in 'src\data\IconKeeper.Data.Layouts.pas',
  IconKeeper.Data.Settings in 'src\data\IconKeeper.Data.Settings.pas',
  IconKeeper.UI.SettingsForm in 'src\ui\IconKeeper.UI.SettingsForm.pas',
  IconKeeper.UI.Theme in 'src\ui\IconKeeper.UI.Theme.pas',
  IconKeeper.UI.TrayForm in 'src\ui\IconKeeper.UI.TrayForm.pas';

const
  // Local\ = per sessie: elke aangemelde gebruiker (ook via RDP) krijgt zijn eigen instantie.
  scSingleInstanceMutex = 'Local\DesktopIconKeeper.SingleInstance';
  scApplicationTitle = 'DesktopIconKeeper';

procedure RunApplication;
var
  lMutex: THandle;
  lTrayForm: TTrayForm;
begin
  lMutex := CreateMutex(nil, False, scSingleInstanceMutex);
  if (lMutex = 0) or (GetLastError = ERROR_ALREADY_EXISTS) then
  begin
    if lMutex <> 0 then
    begin
      CloseHandle(lMutex);
    end;
    exit;
  end;
  try
    Application.Initialize;
    Application.MainFormOnTaskbar := False;
    Application.ShowMainForm := False;
    Application.Title := scApplicationTitle;
    Application.CreateForm(TTrayForm, lTrayForm);
    Application.Run;
  finally
    CloseHandle(lMutex);
  end;
end;

begin
  RunApplication;
end.
