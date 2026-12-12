unit IconKeeper.Core.DisplayConfig;

{ Sleutel van een schermconfiguratie: alle actieve monitoren met hun rect (in
  fysieke pixels, de app is per-monitor-DPI-aware v2), DPI en primair-vlag.
  Genormaliseerd tot bijvoorbeeld "2560x1440@0,0/144P|1920x1080@2560,0/96".

  Marge voor verschoven schermen (TryMatch): een opgeslagen opstelling geldt
  als dezelfde als elk huidig scherm een opgeslagen scherm heeft met dezelfde
  resolutie, DPI en primair-vlag, hooguit AMargin pixels verschoven (horizontaal
  en verticaal). Primair staat altijd op 0,0, dus de verschuiving is die
  tegenover de hoofdmonitor. TranslatePoint rekent een iconpositie dan om naar
  het verschoven scherm: het icoon schuift mee met zijn eigen scherm.

  Iconposities (IFolderView) zijn coordinaten in de bureaublad-view, die het
  hele virtuele scherm beslaat: 0,0 is de linkerbovenhoek van het virtuele
  scherm (VirtualOrigin), niet die van de hoofdmonitor. }

interface

uses
  Winapi.Windows;

type
  /// <summary>Eén actieve monitor zoals die in de sleutel terechtkomt.</summary>
  TMonitorDescriptor = record
    Bounds: TRect;
    Dpi: Cardinal;
    IsPrimary: Boolean;
    /// <summary>Het sleuteldeel van deze monitor, bijvoorbeeld "2560x1440@0,0/144P".</summary>
    function BuildKeyPart: string;
    /// <summary>Leesbare omschrijving, bijvoorbeeld "2560x1440 144 dpi (primair)".</summary>
    function BuildDescription: string;
  end;

  /// <summary>De complete monitoropstelling op één moment.</summary>
  TDisplayConfiguration = record
    Monitors: TArray<TMonitorDescriptor>;
    /// <summary>Leest de huidige opstelling uit, gesorteerd op positie (links, dan boven).</summary>
    class function Capture: TDisplayConfiguration; static;
    /// <summary>Genormaliseerde sleutel; leeg als er geen monitor actief is.</summary>
    function BuildKey: string;
    /// <summary>Leesbare omschrijving voor tooltip, menu en log.</summary>
    function BuildDescription: string;
    /// <summary>Leest een sleutel van BuildKey terug; False als hij niet te lezen is.</summary>
    class function TryParseKey(const AKey: string; out AConfiguration: TDisplayConfiguration): Boolean; static;
    /// <summary>Linkerbovenhoek van het virtuele scherm (= 0,0 van de bureaublad-view).</summary>
    function VirtualOrigin: TPoint;
    /// <summary>True als AStored binnen AMargin pixels dezelfde opstelling is. AMap[i] = index in AStored
    /// van het scherm dat bij Monitors[i] hoort; AMaxShift = de grootste verschuiving.</summary>
    function TryMatch(const AStored: TDisplayConfiguration; const AMargin: Integer; out AMap: TArray<Integer>;
      out AMaxShift: Integer): Boolean;
    /// <summary>Rekent iconpositie APoint uit opstelling AStored om naar deze opstelling (AMap van TryMatch).</summary>
    function TranslatePoint(const AStored: TDisplayConfiguration; const AMap: TArray<Integer>;
      const APoint: TPoint): TPoint;
  end;

implementation

uses
  Winapi.MultiMon,
  Winapi.ShellScaling,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.RegularExpressions,
  System.SysUtils,
  System.Types,
  IconKeeper.Core.Lang;

const
  cDefaultDpi = 96;
  scKeySeparator = '|';
  scPrimaryMarker = 'P';
  scKeyPartFormat = '%dx%d@%d,%d/%d';
  scDescriptionFormat = '%dx%d %d dpi';
  scDescriptionSeparator = ' + ';
resourcestring
  rsPrimaryDescription = ' (primair)';

const
  scKeyPartPattern = '^(\d+)x(\d+)@(-?\d+),(-?\d+)/(\d+)(P?)$';

function EnumMonitorCallback(AMonitor: HMONITOR; ADC: HDC; ARect: PRect; AData: LPARAM): Boolean; stdcall;
var
  lList: TList<TMonitorDescriptor>;
  lInfo: TMonitorInfo;
  lDescriptor: TMonitorDescriptor;
  lDpiX: UINT;
  lDpiY: UINT;
begin
  Result := True;
  lList := TList<TMonitorDescriptor>(Pointer(AData));
  FillChar(lInfo, SizeOf(lInfo), 0);
  lInfo.cbSize := SizeOf(lInfo);
  if not GetMonitorInfo(AMonitor, @lInfo) then
    exit;
  lDescriptor.Bounds := lInfo.rcMonitor;
  lDescriptor.IsPrimary := (lInfo.dwFlags and MONITORINFOF_PRIMARY) <> 0;
  if Succeeded(GetDpiForMonitor(AMonitor, MDT_EFFECTIVE_DPI, lDpiX, lDpiY)) then
  begin
    lDescriptor.Dpi := lDpiX;
  end
  else
  begin
    lDescriptor.Dpi := cDefaultDpi;
  end;
  lList.Add(lDescriptor);
end;

function CompareMonitors(const ALeft, ARight: TMonitorDescriptor): Integer;
begin
  Result := ALeft.Bounds.Left - ARight.Bounds.Left;
  if Result = 0 then
  begin
    Result := ALeft.Bounds.Top - ARight.Bounds.Top;
  end;
end;

{ TMonitorDescriptor }

function TMonitorDescriptor.BuildKeyPart: string;
begin
  Result := Format(scKeyPartFormat, [Bounds.Width, Bounds.Height, Bounds.Left, Bounds.Top, Dpi]);
  if IsPrimary then
  begin
    Result := Result + scPrimaryMarker;
  end;
end;

function TMonitorDescriptor.BuildDescription: string;
begin
  Result := Format(scDescriptionFormat, [Bounds.Width, Bounds.Height, Dpi]);
  if IsPrimary then
  begin
    Result := Result + _(rsPrimaryDescription);
  end;
end;

{ TDisplayConfiguration }

class function TDisplayConfiguration.Capture: TDisplayConfiguration;
var
  lList: TList<TMonitorDescriptor>;
begin
  lList := nil;
  try
    lList := TList<TMonitorDescriptor>.Create;
    EnumDisplayMonitors(0, nil, EnumMonitorCallback, LPARAM(lList));
    lList.Sort(TComparer<TMonitorDescriptor>.Construct(CompareMonitors));
    Result.Monitors := lList.ToArray;
  finally
    FreeAndNil(lList);
  end;
end;

function TDisplayConfiguration.BuildKey: string;
var
  lParts: TArray<string>;
  i: Integer;
begin
  SetLength(lParts, Length(Monitors));
  for i := 0 to High(Monitors) do
  begin
    lParts[i] := Monitors[i].BuildKeyPart;
  end;
  Result := string.Join(scKeySeparator, lParts);
end;

function TDisplayConfiguration.BuildDescription: string;
var
  lParts: TArray<string>;
  i: Integer;
begin
  SetLength(lParts, Length(Monitors));
  for i := 0 to High(Monitors) do
  begin
    lParts[i] := Monitors[i].BuildDescription;
  end;
  Result := string.Join(scDescriptionSeparator, lParts);
end;

class function TDisplayConfiguration.TryParseKey(const AKey: string; out AConfiguration: TDisplayConfiguration): Boolean;
var
  lParts: TArray<string>;
  lMatch: TMatch;
  lLeft: Integer;
  lTop: Integer;
  i: Integer;
begin
  AConfiguration := Default(TDisplayConfiguration);
  Result := False;
  if AKey = '' then
    exit;
  lParts := AKey.Split([scKeySeparator]);
  SetLength(AConfiguration.Monitors, Length(lParts));
  for i := 0 to High(lParts) do
  begin
    lMatch := TRegEx.Match(lParts[i], scKeyPartPattern);
    if not lMatch.Success then
      exit;
    lLeft := StrToInt(lMatch.Groups[3].Value);
    lTop := StrToInt(lMatch.Groups[4].Value);
    AConfiguration.Monitors[i].Bounds := Rect(lLeft, lTop, lLeft + StrToInt(lMatch.Groups[1].Value),
      lTop + StrToInt(lMatch.Groups[2].Value));
    AConfiguration.Monitors[i].Dpi := StrToInt(lMatch.Groups[5].Value);
    AConfiguration.Monitors[i].IsPrimary := lMatch.Groups[6].Value <> '';
  end;
  Result := True;
end;

function TDisplayConfiguration.VirtualOrigin: TPoint;
var
  i: Integer;
begin
  Result := Point(0, 0);
  for i := 0 to High(Monitors) do
  begin
    if (i = 0) or (Monitors[i].Bounds.Left < Result.X) then
    begin
      Result.X := Monitors[i].Bounds.Left;
    end;
    if (i = 0) or (Monitors[i].Bounds.Top < Result.Y) then
    begin
      Result.Y := Monitors[i].Bounds.Top;
    end;
  end;
end;

function TDisplayConfiguration.TryMatch(const AStored: TDisplayConfiguration; const AMargin: Integer;
  out AMap: TArray<Integer>; out AMaxShift: Integer): Boolean;
var
  lUsed: TArray<Boolean>;
  lBest: Integer;
  lBestShift: Integer;
  lShift: Integer;
  i: Integer;
  j: Integer;
begin
  Result := False;
  AMaxShift := 0;
  SetLength(AMap, Length(Monitors));
  if (Length(Monitors) = 0) or (Length(Monitors) <> Length(AStored.Monitors)) then
    exit;
  SetLength(lUsed, Length(AStored.Monitors));
  for i := 0 to High(Monitors) do
  begin
    // Het dichtstbijzijnde, nog vrije opgeslagen scherm met dezelfde maat, DPI en primair-vlag.
    lBest := -1;
    lBestShift := MaxInt;
    for j := 0 to High(AStored.Monitors) do
    begin
      if lUsed[j] or (AStored.Monitors[j].Bounds.Width <> Monitors[i].Bounds.Width)
        or (AStored.Monitors[j].Bounds.Height <> Monitors[i].Bounds.Height)
        or (AStored.Monitors[j].Dpi <> Monitors[i].Dpi) or (AStored.Monitors[j].IsPrimary <> Monitors[i].IsPrimary) then
        continue;
      lShift := Max(Abs(AStored.Monitors[j].Bounds.Left - Monitors[i].Bounds.Left),
        Abs(AStored.Monitors[j].Bounds.Top - Monitors[i].Bounds.Top));
      if (lShift <= AMargin) and (lShift < lBestShift) then
      begin
        lBest := j;
        lBestShift := lShift;
      end;
    end;
    if lBest < 0 then
      exit;
    lUsed[lBest] := True;
    AMap[i] := lBest;
    AMaxShift := Max(AMaxShift, lBestShift);
  end;
  Result := True;
end;

function TDisplayConfiguration.TranslatePoint(const AStored: TDisplayConfiguration; const AMap: TArray<Integer>;
  const APoint: TPoint): TPoint;
var
  lScreen: TPoint;
  lStoredOrigin: TPoint;
  lBest: Integer;
  lBestDistance: Int64;
  lDistance: Int64;
  lDx: Int64;
  lDy: Int64;
  lBounds: TRect;
  i: Integer;
begin
  lStoredOrigin := AStored.VirtualOrigin;
  lScreen := Point(APoint.X + lStoredOrigin.X, APoint.Y + lStoredOrigin.Y);
  // Het scherm waarop het icoon stond: het scherm dat het punt bevat, anders het dichtstbijzijnde.
  lBest := -1;
  lBestDistance := High(Int64);
  for i := 0 to High(Monitors) do
  begin
    lBounds := AStored.Monitors[AMap[i]].Bounds;
    lDx := Max(0, Max(lBounds.Left - lScreen.X, lScreen.X - (lBounds.Right - 1)));
    lDy := Max(0, Max(lBounds.Top - lScreen.Y, lScreen.Y - (lBounds.Bottom - 1)));
    lDistance := lDx * lDx + lDy * lDy;
    if lDistance < lBestDistance then
    begin
      lBest := i;
      lBestDistance := lDistance;
    end;
  end;
  if lBest >= 0 then
  begin
    lBounds := AStored.Monitors[AMap[lBest]].Bounds;
    lScreen.Offset(Monitors[lBest].Bounds.Left - lBounds.Left, Monitors[lBest].Bounds.Top - lBounds.Top);
  end;
  Result := Point(lScreen.X - VirtualOrigin.X, lScreen.Y - VirtualOrigin.Y);
end;

end.
