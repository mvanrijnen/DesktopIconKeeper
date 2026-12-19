unit IconKeeper.Core.LayoutScaling;

{ Omgerekende indeling voor een nieuwe opstelling (TLayoutScaler).

  Is er voor de huidige opstelling niets opgeslagen, ook niet binnen de marge
  verschoven, dan wordt de indeling van de meest vergelijkbare opgeslagen
  opstelling omgerekend, in plaats van Explorers "alles op een rij" te laten staan.

  Koppelen (TryMatch): hetzelfde aantal schermen; het primaire scherm hoort bij
  het primaire, de overige in schermvolgorde (links naar rechts, dan boven naar
  onder, zoals Capture en de sleutel ze sorteren). Hoe vergelijkbaar: de som van
  de relatieve verschillen in breedte, hoogte en DPI (|ln(nieuw/oud)|), 0 = gelijk.

  Omrekenen (ScaleIcons), per icoon en per as, binnen het eigen scherm:
    - midden van de cel in het eerste derde: afstand tot de linker-/bovenrand blijft;
    - in het laatste derde: afstand tot de rechter-/onderrand blijft;
    - daartussen: schuift naar verhouding mee.
  Afstanden schalen mee met de DPI-verhouding, en het icoon blijft binnen het scherm.
  Een kolom iconen langs de rand blijft zo een kolom langs de rand; puur schalen
  zou kolommen naar elkaar toe schuiven en iconen laten overlappen.

  Botsingen: het scherm is verdeeld in cellen van ACell (de spacing van de view).
  Valt een icoon in een bezette cel, dan gaat het naar de dichtstbijzijnde vrije
  cel op hetzelfde scherm, met dezelfde positie binnen de cel. Is het scherm vol,
  dan blijft het icoon waar het berekend is. Iconen worden in de opgeslagen
  volgorde geplaatst. }

interface

uses
  System.Types,
  IconKeeper.Core.DesktopShell,
  IconKeeper.Core.DisplayConfig;

type
  /// <summary>Rekent een opgeslagen indeling om naar een opstelling met andere schermmaten.</summary>
  TLayoutScaler = record
  public
    const
      /// <summary>Celmaat bij 96 dpi als de view geen spacing geeft.</summary>
      cDefaultCellWidth = 75;
      cDefaultCellHeight = 100;
    /// <summary>True als AStored hetzelfde aantal schermen heeft als ACurrent. AMap[i] = index in AStored van
    /// het scherm dat bij ACurrent.Monitors[i] hoort; AScore = verschil (0 = gelijke maten en DPI, lager is beter).</summary>
    class function TryMatch(const ACurrent, AStored: TDisplayConfiguration; out AMap: TArray<Integer>;
      out AScore: Double): Boolean; static;
    /// <summary>Rekent de posities van AIcons uit AStored om naar ACurrent (AMap van TryMatch). ACell is de
    /// celmaat van de view in ACurrent; 0 = standaardmaat naar de DPI van het hoofdscherm.</summary>
    class function ScaleIcons(const ACurrent, AStored: TDisplayConfiguration; const AMap: TArray<Integer>;
      const AIcons: TArray<TDesktopIcon>; const ACell: TSize): TArray<TDesktopIcon>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Math,
  System.SysUtils;

const
  cDefaultDpi = 96;
  cNoMonitor = -1;

{ Index van het primaire scherm, of cNoMonitor. }
function FindPrimary(const AConfiguration: TDisplayConfiguration): Integer;
var
  i: Integer;
begin
  Result := cNoMonitor;
  for i := 0 to High(AConfiguration.Monitors) do
  begin
    if AConfiguration.Monitors[i].IsPrimary then
    begin
      Result := i;
      exit;
    end;
  end;
end;

{ Relatief verschil tussen twee positieve maten: |ln(a/b)|. }
function RelativeDifference(const ANew, AOld: Double): Double;
begin
  if (ANew <= 0) or (AOld <= 0) then
  begin
    Result := 0;
  end
  else
  begin
    Result := Abs(Ln(ANew / AOld));
  end;
end;

function DpiOf(const AMonitor: TMonitorDescriptor): Integer;
begin
  Result := AMonitor.Dpi;
  if Result <= 0 then
  begin
    Result := cDefaultDpi;
  end;
end;

{ Nieuwe positie op één as. ALocal = oude afstand tot de linker-/bovenrand, AOldLength/ANewLength = schermmaat,
  AOldCell/ANewCell = celmaat, AFactor = DPI-verhouding nieuw/oud. }
function MapAxis(const ALocal, AOldLength, ANewLength, AOldCell, ANewCell: Integer; const AFactor: Double): Integer;
var
  lCenter: Double;
begin
  lCenter := ALocal + AOldCell / 2;
  if lCenter <= AOldLength / 3 then
  begin
    Result := Round(ALocal * AFactor);
  end
  else if lCenter >= AOldLength * 2 / 3 then
  begin
    Result := ANewLength - Round((AOldLength - ALocal) * AFactor);
  end
  else
  begin
    Result := Round(lCenter / AOldLength * ANewLength - ANewCell / 2);
  end;
  Result := EnsureRange(Result, 0, Max(0, ANewLength - ANewCell));
end;

{ Het opgeslagen scherm met APoint (virtuele schermcoördinaten), anders het dichtstbijzijnde. }
function FindStoredMonitor(const AStored: TDisplayConfiguration; const APoint: TPoint): Integer;
var
  lBestDistance: Int64;
  lDistance: Int64;
  lDx: Int64;
  lDy: Int64;
  lBounds: TRect;
  i: Integer;
begin
  Result := cNoMonitor;
  lBestDistance := High(Int64);
  for i := 0 to High(AStored.Monitors) do
  begin
    lBounds := AStored.Monitors[i].Bounds;
    lDx := Max(0, Max(lBounds.Left - APoint.X, APoint.X - (lBounds.Right - 1)));
    lDy := Max(0, Max(lBounds.Top - APoint.Y, APoint.Y - (lBounds.Bottom - 1)));
    lDistance := lDx * lDx + lDy * lDy;
    if lDistance < lBestDistance then
    begin
      Result := i;
      lBestDistance := lDistance;
    end;
  end;
end;

{ Sleutel van cel (AColumn, ARow) op scherm AMonitor in de bezettingslijst. }
function CellKey(const AMonitor, AColumn, ARow: Integer): Int64;
begin
  Result := (Int64(AMonitor) shl 40) or (Int64(AColumn and $FFFFF) shl 20) or Int64(ARow and $FFFFF);
end;

{ Dichtstbijzijnde vrije cel rond (AColumn, ARow) binnen AColumns x ARows; False als alles bezet is. }
function FindFreeCell(const AOccupied: TDictionary<Int64, Boolean>; const AMonitor, AColumns, ARows: Integer;
  var AColumn, ARow: Integer): Boolean;
var
  lRing: Integer;
  lBestDistance: Integer;
  lDistance: Integer;
  lBestColumn: Integer;
  lBestRow: Integer;
  lColumn: Integer;
  lRow: Integer;
begin
  for lRing := 1 to Max(AColumns, ARows) do
  begin
    // Binnen één ring de cel die het dichtst bij ligt (eerst dezelfde kolom of rij).
    lBestDistance := MaxInt;
    lBestColumn := 0;
    lBestRow := 0;
    for lColumn := AColumn - lRing to AColumn + lRing do
    begin
      for lRow := ARow - lRing to ARow + lRing do
      begin
        if (Max(Abs(lColumn - AColumn), Abs(lRow - ARow)) <> lRing) or (lColumn < 0) or (lRow < 0)
          or (lColumn >= AColumns) or (lRow >= ARows) or AOccupied.ContainsKey(CellKey(AMonitor, lColumn, lRow)) then
          continue;
        lDistance := Sqr(lColumn - AColumn) + Sqr(lRow - ARow);
        if lDistance < lBestDistance then
        begin
          lBestDistance := lDistance;
          lBestColumn := lColumn;
          lBestRow := lRow;
        end;
      end;
    end;
    if lBestDistance < MaxInt then
    begin
      AColumn := lBestColumn;
      ARow := lBestRow;
      Result := True;
      exit;
    end;
  end;
  Result := False;
end;

{ TLayoutScaler }

class function TLayoutScaler.TryMatch(const ACurrent, AStored: TDisplayConfiguration; out AMap: TArray<Integer>;
  out AScore: Double): Boolean;
var
  lCurrentPrimary: Integer;
  lStoredPrimary: Integer;
  lStoredOthers: TList<Integer>;
  lNext: Integer;
  i: Integer;
begin
  Result := False;
  AScore := 0;
  SetLength(AMap, Length(ACurrent.Monitors));
  if (Length(ACurrent.Monitors) = 0) or (Length(ACurrent.Monitors) <> Length(AStored.Monitors)) then
    exit;
  lCurrentPrimary := FindPrimary(ACurrent);
  lStoredPrimary := FindPrimary(AStored);
  // Zonder primair scherm aan beide kanten: gewoon op volgorde.
  if (lCurrentPrimary = cNoMonitor) or (lStoredPrimary = cNoMonitor) then
  begin
    lCurrentPrimary := cNoMonitor;
    lStoredPrimary := cNoMonitor;
  end;
  lStoredOthers := nil;
  try
    lStoredOthers := TList<Integer>.Create;
    for i := 0 to High(AStored.Monitors) do
    begin
      if i <> lStoredPrimary then
      begin
        lStoredOthers.Add(i);
      end;
    end;
    lNext := 0;
    for i := 0 to High(ACurrent.Monitors) do
    begin
      if i = lCurrentPrimary then
      begin
        AMap[i] := lStoredPrimary;
      end
      else
      begin
        AMap[i] := lStoredOthers[lNext];
        Inc(lNext);
      end;
    end;
  finally
    FreeAndNil(lStoredOthers);
  end;
  for i := 0 to High(ACurrent.Monitors) do
  begin
    AScore := AScore
      + RelativeDifference(ACurrent.Monitors[i].Bounds.Width, AStored.Monitors[AMap[i]].Bounds.Width)
      + RelativeDifference(ACurrent.Monitors[i].Bounds.Height, AStored.Monitors[AMap[i]].Bounds.Height)
      + RelativeDifference(DpiOf(ACurrent.Monitors[i]), DpiOf(AStored.Monitors[AMap[i]]));
  end;
  Result := True;
end;

class function TLayoutScaler.ScaleIcons(const ACurrent, AStored: TDisplayConfiguration; const AMap: TArray<Integer>;
  const AIcons: TArray<TDesktopIcon>; const ACell: TSize): TArray<TDesktopIcon>;
var
  lOccupied: TDictionary<Int64, Boolean>;
  lCurrentOrigin: TPoint;
  lStoredOrigin: TPoint;
  lCell: TSize;
  lOldCell: TSize;
  lScreen: TPoint;
  lStored: Integer;
  lTarget: Integer;
  lOldBounds: TRect;
  lNewBounds: TRect;
  lFactor: Double;
  lX: Integer;
  lY: Integer;
  lColumn: Integer;
  lRow: Integer;
  lColumns: Integer;
  lRows: Integer;
  lPrimary: Integer;
  i: Integer;
  j: Integer;
begin
  Result := Copy(AIcons);
  if (Length(ACurrent.Monitors) = 0) or (Length(AMap) <> Length(ACurrent.Monitors)) then
    exit;
  lCell := ACell;
  if (lCell.cx <= 0) or (lCell.cy <= 0) then
  begin
    lPrimary := Max(0, FindPrimary(ACurrent));
    lCell := TSize.Create(Round(cDefaultCellWidth * DpiOf(ACurrent.Monitors[lPrimary]) / cDefaultDpi),
      Round(cDefaultCellHeight * DpiOf(ACurrent.Monitors[lPrimary]) / cDefaultDpi));
  end;
  lCurrentOrigin := ACurrent.VirtualOrigin;
  lStoredOrigin := AStored.VirtualOrigin;
  lOccupied := nil;
  try
    lOccupied := TDictionary<Int64, Boolean>.Create;
    for i := 0 to High(Result) do
    begin
      lScreen := Point(Result[i].Position.X + lStoredOrigin.X, Result[i].Position.Y + lStoredOrigin.Y);
      lStored := FindStoredMonitor(AStored, lScreen);
      lTarget := cNoMonitor;
      for j := 0 to High(AMap) do
      begin
        if AMap[j] = lStored then
        begin
          lTarget := j;
        end;
      end;
      if lTarget = cNoMonitor then
        continue;
      lOldBounds := AStored.Monitors[lStored].Bounds;
      lNewBounds := ACurrent.Monitors[lTarget].Bounds;
      lFactor := DpiOf(ACurrent.Monitors[lTarget]) / DpiOf(AStored.Monitors[lStored]);
      // De celmaat van de oude opstelling is niet opgeslagen: die van nu, terug naar de oude DPI.
      lOldCell := TSize.Create(Max(1, Round(lCell.cx / lFactor)), Max(1, Round(lCell.cy / lFactor)));
      lX := MapAxis(lScreen.X - lOldBounds.Left, lOldBounds.Width, lNewBounds.Width, lOldCell.cx, lCell.cx, lFactor);
      lY := MapAxis(lScreen.Y - lOldBounds.Top, lOldBounds.Height, lNewBounds.Height, lOldCell.cy, lCell.cy, lFactor);
      lColumns := Max(1, lNewBounds.Width div lCell.cx);
      lRows := Max(1, lNewBounds.Height div lCell.cy);
      lColumn := Min(lX div lCell.cx, lColumns - 1);
      lRow := Min(lY div lCell.cy, lRows - 1);
      if lOccupied.ContainsKey(CellKey(lTarget, lColumn, lRow)) then
      begin
        if FindFreeCell(lOccupied, lTarget, lColumns, lRows, lColumn, lRow) then
        begin
          // Zelfde positie binnen de cel, in de vrije cel.
          lX := lColumn * lCell.cx + lX mod lCell.cx;
          lY := lRow * lCell.cy + lY mod lCell.cy;
        end;
      end;
      lOccupied.AddOrSetValue(CellKey(lTarget, lColumn, lRow), True);
      Result[i].Position := Point(lNewBounds.Left + lX - lCurrentOrigin.X, lNewBounds.Top + lY - lCurrentOrigin.Y);
    end;
  finally
    FreeAndNil(lOccupied);
  end;
end;

end.
