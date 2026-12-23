program DesktopIconKeeperTests;

{ DUnitX-consoletests voor de rekenkundige delen van DesktopIconKeeper (geen Explorer, geen VCL).
  Bouwen en draaien: tools\run-tests.cmd (exitcode = aantal mislukte tests). }

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.Loggers.Console,
  DUnitX.TestFramework,
  IconKeeper.Core.DesktopShell in '..\src\core\IconKeeper.Core.DesktopShell.pas',
  IconKeeper.Core.DisplayConfig in '..\src\core\IconKeeper.Core.DisplayConfig.pas',
  IconKeeper.Core.LayoutScaling in '..\src\core\IconKeeper.Core.LayoutScaling.pas',
  IconKeeper.Data.Layouts in '..\src\data\IconKeeper.Data.Layouts.pas',
  IconKeeper.Data.Settings in '..\src\data\IconKeeper.Data.Settings.pas',
  IconKeeper.Tests.Layouts in 'IconKeeper.Tests.Layouts.pas',
  IconKeeper.Tests.LayoutScaling in 'IconKeeper.Tests.LayoutScaling.pas',
  IconKeeper.Tests.Settings in 'IconKeeper.Tests.Settings.pas';

var
  lLogger: ITestLogger;
  lResults: IRunResults;
  lRunner: ITestRunner;
begin
  try
    TDUnitX.CheckCommandLine;
    lRunner := TDUnitX.CreateRunner;
    lRunner.UseRTTI := True;
    lRunner.FailsOnNoAsserts := False;
    lLogger := TDUnitXConsoleLogger.Create(True);
    lRunner.AddLogger(lLogger);
    lResults := lRunner.Execute;
    if not lResults.AllPassed then
    begin
      System.ExitCode := EXIT_ERRORS;
    end;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
end.
