unit IconKeeper.Tests.LayoutScaling;

{ Tests voor TLayoutScaler: koppelen van schermen, omrekenen per as en botsingen.
  Opstellingen worden opgebouwd uit sleutels (TDisplayConfiguration.TryParseKey),
  in dezelfde volgorde als Capture ze sorteert (links naar rechts). }

interface

uses
  System.Types,
  DUnitX.TestFramework,
  IconKeeper.Core.DesktopShell,
  IconKeeper.Core.DisplayConfig,
  IconKeeper.Core.LayoutScaling;

type
  [TestFixture]
  TLayoutScalerTests = class
  private
    function Config(const AKey: string): TDisplayConfiguration;
    function Icon(const AName: string; const AX, AY: Integer): TDesktopIcon;
    function Scale(const ACurrentKey, AStoredKey: string; const AIcons: TArray<TDesktopIcon>): TArray<TDesktopIcon>;
  public
    [Test]
    procedure TryMatch_DifferentMonitorCount_Fails;
    [Test]
    procedure TryMatch_SameSizes_ScoresZero;
    [Test]
    procedure TryMatch_PrimaryPairsWithPrimary;
    [Test]
    procedure TryMatch_CloserResolution_ScoresLower;
    [Test]
    procedure ScaleIcons_LeftTopEdge_KeepsDistance;
    [Test]
    procedure ScaleIcons_RightBottomEdge_KeepsDistance;
    [Test]
    procedure ScaleIcons_Middle_MovesProportionally;
    [Test]
    procedure ScaleIcons_HigherDpi_ScalesDistance;
    [Test]
    procedure ScaleIcons_SameCell_MovesToNeighbour;
    [Test]
    procedure ScaleIcons_SecondaryOnTheLeft_FollowsVirtualOrigin;
    [Test]
    procedure ScaleIcons_SmallerScreen_StaysInside;
    [Test]
    procedure ScaleIcons_NoCellSize_UsesDefault;
  end;

implementation

uses
  System.SysUtils;

const
  cCell: TSize = (cx: 75; cy: 100);
  scQhd = '2560x1440@0,0/96P';
  scFullHd = '1920x1080@0,0/96P';

function TLayoutScalerTests.Config(const AKey: string): TDisplayConfiguration;
begin
  if not TDisplayConfiguration.TryParseKey(AKey, Result) then
  begin
    raise Exception.CreateFmt('Ongeldige sleutel in test: %s', [AKey]);
  end;
end;

function TLayoutScalerTests.Icon(const AName: string; const AX, AY: Integer): TDesktopIcon;
begin
  Result := Default(TDesktopIcon);
  Result.ParsingName := AName;
  Result.DisplayName := AName;
  Result.Position := Point(AX, AY);
end;

function TLayoutScalerTests.Scale(const ACurrentKey, AStoredKey: string;
  const AIcons: TArray<TDesktopIcon>): TArray<TDesktopIcon>;
var
  lCurrent: TDisplayConfiguration;
  lStored: TDisplayConfiguration;
  lMap: TArray<Integer>;
  lScore: Double;
begin
  lCurrent := Config(ACurrentKey);
  lStored := Config(AStoredKey);
  Assert.IsTrue(TLayoutScaler.TryMatch(lCurrent, lStored, lMap, lScore));
  Result := TLayoutScaler.ScaleIcons(lCurrent, lStored, lMap, AIcons, cCell);
end;

procedure TLayoutScalerTests.TryMatch_DifferentMonitorCount_Fails;
var
  lMap: TArray<Integer>;
  lScore: Double;
begin
  Assert.IsFalse(TLayoutScaler.TryMatch(Config(scFullHd), Config(scQhd + '|1920x1080@2560,0/96'), lMap, lScore));
end;

procedure TLayoutScalerTests.TryMatch_SameSizes_ScoresZero;
var
  lMap: TArray<Integer>;
  lScore: Double;
begin
  // Zelfde maten, ander scherm links: wel te koppelen, verschil 0.
  Assert.IsTrue(TLayoutScaler.TryMatch(Config('1920x1080@-1920,0/96|2560x1440@0,0/96P'),
    Config(scQhd + '|1920x1080@2560,0/96'), lMap, lScore));
  Assert.AreEqual(0.0, lScore, 1E-9);
end;

procedure TLayoutScalerTests.TryMatch_PrimaryPairsWithPrimary;
var
  lMap: TArray<Integer>;
  lScore: Double;
begin
  // Huidig: [0] = extra scherm links, [1] = primair. Opgeslagen: [0] = primair, [1] = extra rechts.
  Assert.IsTrue(TLayoutScaler.TryMatch(Config('2560x1440@-2560,0/96|1920x1080@0,0/96P'),
    Config(scFullHd + '|2560x1440@1920,0/96'), lMap, lScore));
  Assert.AreEqual(1, lMap[0]);
  Assert.AreEqual(0, lMap[1]);
end;

procedure TLayoutScalerTests.TryMatch_CloserResolution_ScoresLower;
var
  lMap: TArray<Integer>;
  lToQhd: Double;
  lToHd: Double;
begin
  Assert.IsTrue(TLayoutScaler.TryMatch(Config(scFullHd), Config(scQhd), lMap, lToQhd));
  Assert.IsTrue(TLayoutScaler.TryMatch(Config(scFullHd), Config('1280x720@0,0/96P'), lMap, lToHd));
  Assert.IsTrue(lToQhd < lToHd, Format('%.3f < %.3f', [lToQhd, lToHd]));
end;

procedure TLayoutScalerTests.ScaleIcons_LeftTopEdge_KeepsDistance;
var
  lResult: TArray<TDesktopIcon>;
begin
  lResult := Scale(scFullHd, scQhd, [Icon('a', 10, 10), Icon('b', 10, 110)]);
  Assert.AreEqual(Point(10, 10), lResult[0].Position);
  Assert.AreEqual(Point(10, 110), lResult[1].Position);
end;

procedure TLayoutScalerTests.ScaleIcons_RightBottomEdge_KeepsDistance;
var
  lResult: TArray<TDesktopIcon>;
begin
  // 85 px van de rechterrand en 110 px van de onderrand blijft zo.
  lResult := Scale(scFullHd, scQhd, [Icon('a', 2560 - 85, 1440 - 110)]);
  Assert.AreEqual(Point(1920 - 85, 1080 - 110), lResult[0].Position);
end;

procedure TLayoutScalerTests.ScaleIcons_Middle_MovesProportionally;
var
  lResult: TArray<TDesktopIcon>;
begin
  // Midden van de cel op x = 1277.5 van 2560 -> 958.1 van 1920, min een halve cel = 920.6.
  lResult := Scale(scFullHd, scQhd, [Icon('a', 1240, 10)]);
  Assert.AreEqual(921, lResult[0].Position.X);
  Assert.AreEqual(10, lResult[0].Position.Y);
end;

procedure TLayoutScalerTests.ScaleIcons_HigherDpi_ScalesDistance;
var
  lResult: TArray<TDesktopIcon>;
begin
  // Zelfde pixels, 150% schaal: de afstand tot de rand groeit mee.
  lResult := Scale('2560x1440@0,0/144P', scQhd, [Icon('a', 100, 20)]);
  Assert.AreEqual(Point(150, 30), lResult[0].Position);
end;

procedure TLayoutScalerTests.ScaleIcons_SameCell_MovesToNeighbour;
var
  lResult: TArray<TDesktopIcon>;
  lFirstCell: TPoint;
  lSecondCell: TPoint;
begin
  // Twee iconen naast elkaar in het midden vallen na verkleinen in dezelfde cel.
  lResult := Scale(scFullHd, scQhd, [Icon('a', 1240, 500), Icon('b', 1300, 500)]);
  lFirstCell := Point(lResult[0].Position.X div cCell.cx, lResult[0].Position.Y div cCell.cy);
  lSecondCell := Point(lResult[1].Position.X div cCell.cx, lResult[1].Position.Y div cCell.cy);
  Assert.AreNotEqual(lFirstCell, lSecondCell);
  Assert.IsTrue((Abs(lFirstCell.X - lSecondCell.X) <= 1) and (Abs(lFirstCell.Y - lSecondCell.Y) <= 1),
    'het tweede icoon hoort in een aangrenzende cel');
end;

procedure TLayoutScalerTests.ScaleIcons_SecondaryOnTheLeft_FollowsVirtualOrigin;
var
  lResult: TArray<TDesktopIcon>;
begin
  // Opgeslagen: primair 0,0 en extra scherm rechts. Nu: extra scherm (groter) links, dus de view begint op -2560.
  lResult := Scale('2560x1440@-2560,0/96|1920x1080@0,0/96P', scFullHd + '|1920x1080@1920,0/96',
    [Icon('primair', 10, 10), Icon('extra', 1930, 10)]);
  Assert.AreEqual(Point(2570, 10), lResult[0].Position);
  Assert.AreEqual(Point(10, 10), lResult[1].Position);
end;

procedure TLayoutScalerTests.ScaleIcons_SmallerScreen_StaysInside;
var
  lResult: TArray<TDesktopIcon>;
  lIcon: TDesktopIcon;
begin
  lResult := Scale('1280x720@0,0/96P', scQhd, [Icon('a', 2400, 1300), Icon('b', 1800, 900), Icon('c', 0, 1400)]);
  for lIcon in lResult do
  begin
    Assert.IsTrue((lIcon.Position.X >= 0) and (lIcon.Position.X <= 1280 - cCell.cx), lIcon.ParsingName + ' x');
    Assert.IsTrue((lIcon.Position.Y >= 0) and (lIcon.Position.Y <= 720 - cCell.cy), lIcon.ParsingName + ' y');
  end;
end;

procedure TLayoutScalerTests.ScaleIcons_NoCellSize_UsesDefault;
var
  lCurrent: TDisplayConfiguration;
  lStored: TDisplayConfiguration;
  lMap: TArray<Integer>;
  lScore: Double;
  lResult: TArray<TDesktopIcon>;
begin
  lCurrent := Config(scFullHd);
  lStored := Config(scQhd);
  Assert.IsTrue(TLayoutScaler.TryMatch(lCurrent, lStored, lMap, lScore));
  lResult := TLayoutScaler.ScaleIcons(lCurrent, lStored, lMap, [Icon('a', 2560 - 85, 10)], TSize.Create(0, 0));
  // Standaardcel 75 breed bij 96 dpi: rechts verankerd, 85 px van de rand.
  Assert.AreEqual(Point(1920 - 85, 10), lResult[0].Position);
end;

initialization
  TDUnitX.RegisterTestFixture(TLayoutScalerTests);

end.
