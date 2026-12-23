unit IconKeeper.Tests.Layouts;

{ Tests voor TLayoutStore: ongeldige en vergrendelde bestanden kosten geen opgeslagen indelingen. }

interface

uses
  DUnitX.TestFramework,
  IconKeeper.Data.Layouts;

type
  [TestFixture]
  TLayoutStoreTests = class
  private
    FFolder: string;
    FFileName: string;
    FStore: TLayoutStore;
    procedure WriteValidFile;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SaveAndLoad_KeepsLayouts;
    [Test]
    procedure Load_InvalidDate_KeepsAllLayouts;
    [Test]
    procedure Load_InvalidFile_IsKeptAndBackupIsRead;
    [Test]
    procedure Load_InvalidFileWithoutBackup_IsKept;
    [Test]
    procedure Save_AfterLockedLoad_MergesFile;
    [Test]
    procedure Save_WhileStillLocked_LeavesFileAlone;
    [Test]
    procedure Previous_SurvivesOrdinarySaveAndReload;
    [Test]
    procedure SwapPrevious_TwiceIsUndone;
    [Test]
    procedure SwapPrevious_WithoutPrevious_Fails;
    [Test]
    procedure IsReplacementRisky_MovedOnlyWhenUnconfirmed;
    [Test]
    procedure IsReplacementRisky_AddedOrFewRemoved_IsNot;
    [Test]
    procedure IsReplacementRisky_HalfMissing_Is;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  IconKeeper.Core.DesktopShell;

const
  scKeyA = '1920x1080@0,0/96P';
  scKeyB = '2560x1440@0,0/96P';
  scKeyC = '800x600@0,0/96P';
  scInvalid = '{"version":1,"layouts":{';

function CreateIcons(const AX: Integer): TArray<TDesktopIcon>;
begin
  SetLength(Result, 1);
  Result[0].ParsingName := 'a';
  Result[0].DisplayName := 'a';
  Result[0].Position := Point(AX, 20);
end;

function CreateMany(const ACount: Integer): TArray<TDesktopIcon>;
var
  i: Integer;
begin
  SetLength(Result, ACount);
  for i := 0 to High(Result) do
  begin
    Result[i].ParsingName := IntToStr(i);
    Result[i].DisplayName := Result[i].ParsingName;
    Result[i].Position := Point(i, i);
  end;
end;

procedure TLayoutStoreTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FFolder);
  FFileName := TPath.Combine(FFolder, 'layouts.json');
  FStore := TLayoutStore.Create(FFileName);
end;

procedure TLayoutStoreTests.TearDown;
begin
  FreeAndNil(FStore);
  TDirectory.Delete(FFolder, True);
end;

procedure TLayoutStoreTests.WriteValidFile;
var
  lStore: TLayoutStore;
begin
  lStore := nil;
  try
    lStore := TLayoutStore.Create(FFileName);
    lStore.StoreLayout(scKeyA, 'A', CreateIcons(1));
    lStore.StoreLayout(scKeyB, 'B', CreateIcons(2));
    lStore.Save;
  finally
    FreeAndNil(lStore);
  end;
end;

procedure TLayoutStoreTests.SaveAndLoad_KeepsLayouts;
var
  lLayout: TLayoutSnapshot;
begin
  WriteValidFile;
  FStore.Load;
  Assert.AreEqual(2, Integer(Length(FStore.GetLayouts)));
  Assert.IsTrue(FStore.TryGetLayout(scKeyB, lLayout));
  Assert.AreEqual(2, lLayout.Icons[0].Position.X);
end;

procedure TLayoutStoreTests.Load_InvalidDate_KeepsAllLayouts;
begin
  TFile.WriteAllText(FFileName, '{"version":1,"layouts":{"' + scKeyA + '":{"savedUtc":"kapot","items":[]},"'
    + scKeyB + '":{"savedUtc":"2026-12-12T09:15:00.000Z","items":[]}}}');
  FStore.Load;
  Assert.IsTrue(FStore.IsLayoutStored(scKeyA));
  Assert.IsTrue(FStore.IsLayoutStored(scKeyB));
end;

procedure TLayoutStoreTests.Load_InvalidFile_IsKeptAndBackupIsRead;
begin
  WriteValidFile;
  TFile.Move(FFileName, FFileName + '.bak');
  TFile.WriteAllText(FFileName, scInvalid);
  Assert.WillRaise(FStore.Load, ELayoutStore);
  Assert.AreEqual(scInvalid, TFile.ReadAllText(FFileName + '.corrupt'));
  Assert.IsTrue(FStore.IsLayoutStored(scKeyA));
  Assert.IsTrue(FStore.IsLayoutStored(scKeyB));
  // Zonder save ertussen: een herstart direct hierna heeft de indelingen ook.
  FStore.Load;
  Assert.AreEqual(2, Integer(Length(FStore.GetLayouts)));
end;

procedure TLayoutStoreTests.Load_InvalidFileWithoutBackup_IsKept;
begin
  TFile.WriteAllText(FFileName, scInvalid);
  Assert.WillRaise(FStore.Load, ELayoutStore);
  FStore.StoreLayout(scKeyC, 'C', CreateIcons(3));
  FStore.Save;
  Assert.AreEqual(scInvalid, TFile.ReadAllText(FFileName + '.corrupt'));
end;

procedure TLayoutStoreTests.Save_AfterLockedLoad_MergesFile;
var
  lLock: TFileStream;
  lLayout: TLayoutSnapshot;
begin
  WriteValidFile;
  lLock := nil;
  try
    lLock := TFileStream.Create(FFileName, fmOpenRead or fmShareExclusive);
    Assert.WillRaiseAny(FStore.Load);
  finally
    FreeAndNil(lLock);
  end;
  FStore.StoreLayout(scKeyA, 'A', CreateIcons(9));
  FStore.Save;
  FStore.Load;
  Assert.IsTrue(FStore.IsLayoutStored(scKeyB));
  Assert.IsTrue(FStore.TryGetLayout(scKeyA, lLayout));
  Assert.AreEqual(9, lLayout.Icons[0].Position.X, 'de nieuwste indeling wint');
end;

procedure TLayoutStoreTests.Save_WhileStillLocked_LeavesFileAlone;
var
  lLock: TFileStream;
  lBefore: string;
begin
  WriteValidFile;
  lBefore := TFile.ReadAllText(FFileName);
  lLock := nil;
  try
    lLock := TFileStream.Create(FFileName, fmOpenRead or fmShareExclusive);
    Assert.WillRaiseAny(FStore.Load);
    FStore.StoreLayout(scKeyC, 'C', CreateIcons(3));
    Assert.WillRaiseAny(FStore.Save);
    Assert.IsTrue(FStore.IsSavePending, 'na een mislukte save');
  finally
    FreeAndNil(lLock);
  end;
  Assert.AreEqual(lBefore, TFile.ReadAllText(FFileName));
  FStore.Save;
  Assert.IsFalse(FStore.IsSavePending, 'na een geslaagde save');
end;

procedure TLayoutStoreTests.Previous_SurvivesOrdinarySaveAndReload;
var
  lLayout: TLayoutSnapshot;
begin
  FStore.StoreLayout(scKeyA, 'A', CreateIcons(1));
  FStore.StorePrevious(scKeyA, CreateIcons(5), 0);
  FStore.StoreLayout(scKeyA, 'A', CreateIcons(2));
  FStore.Save;
  FStore.Load;
  Assert.IsTrue(FStore.TryGetLayout(scKeyA, lLayout));
  Assert.AreEqual(2, lLayout.Icons[0].Position.X);
  Assert.IsTrue(lLayout.IsPreviousAvailable);
  Assert.AreEqual(5, lLayout.PreviousIcons[0].Position.X);
end;

procedure TLayoutStoreTests.SwapPrevious_TwiceIsUndone;
var
  lLayout: TLayoutSnapshot;
begin
  FStore.StoreLayout(scKeyA, 'A', CreateIcons(1));
  FStore.StorePrevious(scKeyA, CreateIcons(5), 0);
  Assert.IsTrue(FStore.SwapPrevious(scKeyA));
  Assert.IsTrue(FStore.TryGetLayout(scKeyA, lLayout));
  Assert.AreEqual(5, lLayout.Icons[0].Position.X);
  Assert.AreEqual(1, lLayout.PreviousIcons[0].Position.X);
  Assert.IsTrue(FStore.SwapPrevious(scKeyA));
  Assert.IsTrue(FStore.TryGetLayout(scKeyA, lLayout));
  Assert.AreEqual(1, lLayout.Icons[0].Position.X);
end;

procedure TLayoutStoreTests.SwapPrevious_WithoutPrevious_Fails;
begin
  FStore.StoreLayout(scKeyA, 'A', CreateIcons(1));
  Assert.IsFalse(FStore.SwapPrevious(scKeyA));
  Assert.IsFalse(FStore.SwapPrevious(scKeyB));
end;

procedure TLayoutStoreTests.IsReplacementRisky_MovedOnlyWhenUnconfirmed;
begin
  Assert.IsTrue(TLayoutStore.IsReplacementRisky(CreateIcons(1), CreateIcons(2), True));
  Assert.IsFalse(TLayoutStore.IsReplacementRisky(CreateIcons(1), CreateIcons(2), False));
  Assert.IsFalse(TLayoutStore.IsReplacementRisky(CreateIcons(1), CreateIcons(1), True));
end;

procedure TLayoutStoreTests.IsReplacementRisky_AddedOrFewRemoved_IsNot;
begin
  Assert.IsFalse(TLayoutStore.IsReplacementRisky(CreateMany(6), CreateMany(8), True));
  Assert.IsFalse(TLayoutStore.IsReplacementRisky(CreateMany(8), CreateMany(6), True));
  // Eén van de twee iconen verwijderen is gewoon gebruik.
  Assert.IsFalse(TLayoutStore.IsReplacementRisky(CreateMany(2), CreateMany(1), False));
end;

procedure TLayoutStoreTests.IsReplacementRisky_HalfMissing_Is;
begin
  Assert.IsTrue(TLayoutStore.IsReplacementRisky(CreateMany(8), CreateMany(4), False));
end;

initialization
  TDUnitX.RegisterTestFixture(TLayoutStoreTests);

end.
