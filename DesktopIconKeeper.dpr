program DesktopIconKeeper;

{ Tray-applicatie die per schermconfiguratie de posities van de bureaublad-
  iconen onthoudt en ze terugzet zodra die configuratie terugkomt. }

{$R 'DesktopIconKeeper.Version.res' 'DesktopIconKeeper.Version.rc'}

uses
  // Eerst: beperkt het DLL-zoekpad tot System32 voordat een andere unit een DLL op naam laadt.
  mvr.Win.DllSearch,
  System.SysUtils,
  Vcl.Forms,
  mvr.Win.SingleInstance,
  IconKeeper.Core.DesktopShell in 'src\core\IconKeeper.Core.DesktopShell.pas',
  IconKeeper.Core.DisplayConfig in 'src\core\IconKeeper.Core.DisplayConfig.pas',
  IconKeeper.Core.LayoutScaling in 'src\core\IconKeeper.Core.LayoutScaling.pas',
  IconKeeper.Core.Engine in 'src\core\IconKeeper.Core.Engine.pas',
  IconKeeper.Data.Layouts in 'src\data\IconKeeper.Data.Layouts.pas',
  IconKeeper.Data.Settings in 'src\data\IconKeeper.Data.Settings.pas',
  IconKeeper.UI.SettingsForm in 'src\ui\IconKeeper.UI.SettingsForm.pas',
  IconKeeper.UI.TrayForm in 'src\ui\IconKeeper.UI.TrayForm.pas';

const
  // Mutex Local\DesktopIconKeeper.SingleInstance: per sessie, dus elke aangemelde gebruiker (ook via RDP) krijgt
  // zijn eigen instantie.
  scInstanceName = 'DesktopIconKeeper';
  scApplicationTitle = 'DesktopIconKeeper';

procedure RunApplication;
var
  lInstance: TSingleInstance;
  lTrayForm: TTrayForm;
begin
  lInstance := nil;
  try
    lInstance := TSingleInstance.Create(scInstanceName);
    // Draait er al een: die zit in de tray en heeft geen venster om te tonen, dus gewoon stoppen.
    if not lInstance.IsFirst then
      exit;
    Application.Initialize;
    Application.MainFormOnTaskbar := False;
    Application.ShowMainForm := False;
    Application.Title := scApplicationTitle;
    Application.CreateForm(TTrayForm, lTrayForm);
    Application.Run;
  finally
    FreeAndNil(lInstance);
  end;
end;

begin
  RunApplication;
end.
