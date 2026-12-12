unit IconKeeper.Core.DisplayConfig;

{ Sleutel van een schermconfiguratie: alle actieve monitoren met hun rect (in
  fysieke pixels, de app is per-monitor-DPI-aware v2), DPI en primair-vlag.
  Genormaliseerd tot bijvoorbeeld "2560x1440@0,0/144P|1920x1080@2560,0/96". }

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
  end;

implementation

uses
  Winapi.MultiMon,
  Winapi.ShellScaling,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.SysUtils;

const
  cDefaultDpi = 96;
  scKeySeparator = '|';
  scPrimaryMarker = 'P';
  scKeyPartFormat = '%dx%d@%d,%d/%d';
  scDescriptionFormat = '%dx%d %d dpi';
  scPrimaryDescription = ' (primair)';
  scDescriptionSeparator = ' + ';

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
    Result := Result + scPrimaryDescription;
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

end.
