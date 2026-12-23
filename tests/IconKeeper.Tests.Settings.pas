unit IconKeeper.Tests.Settings;

{ Tests voor TAppSettings: ontbrekende en ongeldige waarden, en bestanden van een oudere versie. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAppSettingsTests = class
  private
    FFolder: string;
    FFileName: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Load_MissingKeys_KeepsDefaults;
    [Test]
    procedure Load_InvalidValues_KeepsDefaults;
    [Test]
    procedure Load_FileWithoutVersion_TurnsScaledRestoreOn;
    [Test]
    procedure SaveAndLoad_KeepsChosenValues;
    [Test]
    procedure Save_AfterInvalidFile_KeepsThatFile;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  IconKeeper.Data.Settings;

procedure TAppSettingsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
  FFileName := TPath.Combine(FFolder, 'settings.json');
end;

procedure TAppSettingsTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
end;

procedure TAppSettingsTests.Load_MissingKeys_KeepsDefaults;
var
  lSettings: TAppSettings;
begin
  TFile.WriteAllText(FFileName, '{"version":1,"settleDelayMs":3000}');
  lSettings := nil;
  try
    lSettings := TAppSettings.Create(FFileName);
    lSettings.Load;
    Assert.AreEqual(3000, lSettings.SettleDelayMs);
    Assert.AreEqual(TAppSettings.cDefaultDetectionIntervalMs, lSettings.DetectionIntervalMs);
    Assert.AreEqual(TAppSettings.cDefaultVerifyDelayMs, lSettings.VerifyDelayMs);
    Assert.AreEqual(TAppSettings.cDefaultMaxRestoreAttempts, lSettings.MaxRestoreAttempts);
    Assert.AreEqual(TAppSettings.cDefaultShiftMarginPx, lSettings.ShiftMarginPx);
    Assert.IsTrue(lSettings.ScaledRestore, 'ScaledRestore');
    Assert.IsTrue(lSettings.BalloonsEnabled, 'BalloonsEnabled');
    Assert.IsTrue(lSettings.LoggingEnabled, 'LoggingEnabled');
    Assert.IsTrue(lSettings.CheckForUpdates, 'CheckForUpdates');
    Assert.IsFalse(lSettings.Paused, 'Paused');
    Assert.AreEqual('system', lSettings.Language);
    Assert.AreEqual('system', lSettings.Theme);
  finally
    FreeAndNil(lSettings);
  end;
end;

procedure TAppSettingsTests.Load_InvalidValues_KeepsDefaults;
var
  lSettings: TAppSettings;
begin
  TFile.WriteAllText(FFileName, '{"version":1,"detectionIntervalMs":"abc","shiftMarginPx":null,"scaledRestore":[]}');
  lSettings := nil;
  try
    lSettings := TAppSettings.Create(FFileName);
    lSettings.Load;
    Assert.AreEqual(TAppSettings.cDefaultDetectionIntervalMs, lSettings.DetectionIntervalMs);
    Assert.AreEqual(TAppSettings.cDefaultShiftMarginPx, lSettings.ShiftMarginPx);
    Assert.IsTrue(lSettings.ScaledRestore);
  finally
    FreeAndNil(lSettings);
  end;
end;

procedure TAppSettingsTests.Load_FileWithoutVersion_TurnsScaledRestoreOn;
var
  lSettings: TAppSettings;
begin
  TFile.WriteAllText(FFileName, '{"scaledRestore":false,"shiftMarginPx":0,"checkForUpdates":false}');
  lSettings := nil;
  try
    lSettings := TAppSettings.Create(FFileName);
    lSettings.Load;
    Assert.IsTrue(lSettings.ScaledRestore);
    // De andere waarden kunnen een eigen keuze zijn en blijven staan.
    Assert.AreEqual(0, lSettings.ShiftMarginPx);
    Assert.IsFalse(lSettings.CheckForUpdates);
  finally
    FreeAndNil(lSettings);
  end;
end;

procedure TAppSettingsTests.SaveAndLoad_KeepsChosenValues;
var
  lSettings: TAppSettings;
begin
  lSettings := nil;
  try
    lSettings := TAppSettings.Create(FFileName);
    lSettings.ScaledRestore := False;
    lSettings.ShiftMarginPx := 0;
    lSettings.Save;
    lSettings.Load;
    Assert.IsFalse(lSettings.ScaledRestore);
    Assert.AreEqual(0, lSettings.ShiftMarginPx);
  finally
    FreeAndNil(lSettings);
  end;
end;

procedure TAppSettingsTests.Save_AfterInvalidFile_KeepsThatFile;
const
  scInvalid = '{"paused":true';
var
  lSettings: TAppSettings;
begin
  TFile.WriteAllText(FFileName, scInvalid);
  lSettings := nil;
  try
    lSettings := TAppSettings.Create(FFileName);
    Assert.WillRaise(lSettings.Load, EAppSettings);
    lSettings.Save;
    Assert.AreEqual(scInvalid, TFile.ReadAllText(FFileName + '.corrupt'));
    lSettings.Load;
  finally
    FreeAndNil(lSettings);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAppSettingsTests);

end.
