unit IconKeeper.Core.DesktopShell;

{ Toegang tot de bureaublad-view van Explorer via de shell-API, niet via de
  SysListView32 met VirtualAllocEx:
    IShellWindows.FindWindowSW(CSIDL_DESKTOP, SWC_DESKTOP, SWFO_NEEDDISPATCH)
      -> IServiceProvider -> IShellBrowser -> QueryActiveShellView -> IFolderView(2).
  De view wordt gecachet. Na een herstart van Explorer is de proxy dood; elke
  publieke methode haalt de view dan één keer opnieuw op en probeert het nog eens. }

interface

uses
  Winapi.ShlObj,
  Winapi.Windows,
  System.SysUtils,
  System.Types;

type
  /// <summary>Eén icoon op het bureaublad. ParsingName (pad of CLSID-string) is de identiteit.</summary>
  TDesktopIcon = record
    ParsingName: string;
    DisplayName: string;
    Position: TPoint;
  end;

  /// <summary>Relevante folder-vlaggen van de bureaublad-view.</summary>
  TDesktopViewFlags = record
    IsAutoArrange: Boolean;
    IsSnapToGrid: Boolean;
  end;

  /// <summary>Uitkomst van het terugzetten van posities.</summary>
  TApplyResult = record
    Moved: Integer;
    Unchanged: Integer;
    Missing: Integer;
  end;

  /// <summary>De bureaublad-view is niet bereikbaar (Explorer draait niet of is nog niet klaar).</summary>
  EDesktopShell = class(Exception);

  /// <summary>Leest en zet posities van bureaublad-iconen.</summary>
  TDesktopShell = class
  private
    FFolderView: IFolderView;
    function AcquireFolderView: IFolderView;
    function GetFolderView: IFolderView;
    function ReadIconsFrom(const AView: IFolderView): TArray<TDesktopIcon>;
    function ReadViewFlagsFrom(const AView: IFolderView): TDesktopViewFlags;
    function ApplyPositionsTo(const AView: IFolderView; const AIcons: TArray<TDesktopIcon>): TApplyResult;
    function ReadSpacingFrom(const AView: IFolderView): TSize;
  public
    /// <summary>Vergeet de gecachte view; de volgende aanroep haalt hem opnieuw op (na herstart van Explorer).</summary>
    procedure ResetView;
    /// <summary>Alle iconen met hun huidige positie.</summary>
    function ReadIcons: TArray<TDesktopIcon>;
    /// <summary>Automatisch schikken en uitlijnen op raster.</summary>
    function ReadViewFlags: TDesktopViewFlags;
    /// <summary>Afstand tussen iconen (de celmaat van het raster) in pixels; 0,0 als de view hem niet geeft.</summary>
    function ReadSpacing: TSize;
    /// <summary>Zet de iconen uit AIcons terug. Items die niet meer bestaan worden overgeslagen, nieuwe items blijven staan.</summary>
    function ApplyPositions(const AIcons: TArray<TDesktopIcon>): TApplyResult;
  end;

implementation

uses
  Winapi.ActiveX,
  Winapi.ShLwApi,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Win.ComObj,
  mvr.Core.Lang;

const
  CLSID_ShellWindows: TGUID = '{9BA05972-F6A8-11CF-A442-00A0C90A8F39}';
  SWC_DESKTOP = $00000008;
  SWFO_NEEDDISPATCH = $00000001;

resourcestring
  rsDesktopNotFound = 'De bureaublad-view van Explorer is niet gevonden.';

type
  { Eigen declaratie (zelfde vtable als in System.Win.InternetExplorer), zodat we
    die unit met zijn OLE-control-afhankelijkheden niet hoeven te linken. }
  IShellWindows = interface(IDispatch)
    ['{85CB6900-4D95-11CF-960C-0080C7F4EE85}']
    function Get_Count: Integer; safecall;
    function Item(AIndex: OleVariant): IDispatch; safecall;
    function _NewEnum: IUnknown; safecall;
    procedure Register(const APid: IDispatch; AHwnd: Integer; ASwClass: Integer; out ACookie: Integer); safecall;
    procedure RegisterPending(AThreadId: Integer; const ALoc: OleVariant; const ALocRoot: OleVariant; ASwClass: Integer; out ACookie: Integer); safecall;
    procedure Revoke(ACookie: Integer); safecall;
    procedure OnNavigate(ACookie: Integer; const ALoc: OleVariant); safecall;
    procedure OnActivated(ACookie: Integer; AActive: WordBool); safecall;
    function FindWindowSW(const ALoc: OleVariant; const ALocRoot: OleVariant; ASwClass: Integer; out AHwnd: Integer; AOptions: Integer): IDispatch; safecall;
    procedure OnCreated(ACookie: Integer; const AUnk: IUnknown); safecall;
    procedure ProcessAttachDetach(AAttach: WordBool); safecall;
  end;

  { Een item uit de view met zijn PIDL. De PIDL is van ons en moet vrijgegeven worden. }
  TViewItem = record
    Icon: TDesktopIcon;
    Pidl: PItemIDList;
  end;

function GetItemName(const AFolder: IShellFolder; const APidl: PItemIDList; const AFlags: DWORD): string;
var
  lStrRet: TStrRet;
  lName: PWideChar;
begin
  Result := '';
  FillChar(lStrRet, SizeOf(lStrRet), 0);
  if Failed(AFolder.GetDisplayNameOf(APidl, AFlags, lStrRet)) then
    exit;
  if Failed(StrRetToStr(@lStrRet, APidl, lName)) then
    exit;
  try
    Result := lName;
  finally
    CoTaskMemFree(lName);
  end;
end;

procedure FreeViewItems(const AItems: TArray<TViewItem>);
var
  lItem: TViewItem;
begin
  for lItem in AItems do
  begin
    CoTaskMemFree(lItem.Pidl);
  end;
end;

function CollectViewItems(const AView: IFolderView): TArray<TViewItem>;
var
  lFolder: IShellFolder;
  lEnum: IEnumIDList;
  lPidl: PItemIDList;
  lFetched: ULONG;
  lItem: TViewItem;
  lList: TList<TViewItem>;
begin
  OleCheck(AView.GetFolder(IShellFolder, lFolder));
  OleCheck(AView.Items(SVGIO_ALLVIEW, IEnumIDList, lEnum));
  lList := nil;
  try
    lList := TList<TViewItem>.Create;
    try
      lFetched := 0;
      while lEnum.Next(1, lPidl, lFetched) = S_OK do
      begin
        lItem.Pidl := lPidl;
        lItem.Icon.ParsingName := GetItemName(lFolder, lPidl, SHGDN_FORPARSING);
        lItem.Icon.DisplayName := GetItemName(lFolder, lPidl, SHGDN_NORMAL);
        lItem.Icon.Position := Point(0, 0);
        if (lItem.Icon.ParsingName <> '') and Succeeded(AView.GetItemPosition(lPidl, lItem.Icon.Position)) then
        begin
          lList.Add(lItem);
        end
        else
        begin
          CoTaskMemFree(lPidl);
        end;
      end;
      Result := lList.ToArray;
    except
      FreeViewItems(lList.ToArray);
      raise;
    end;
  finally
    FreeAndNil(lList);
  end;
end;

{ TDesktopShell }

function TDesktopShell.AcquireFolderView: IFolderView;
var
  lShellWindows: IShellWindows;
  lDispatch: IDispatch;
  lServiceProvider: IServiceProvider;
  lBrowser: IShellBrowser;
  lShellView: IShellView;
  lLocation: OleVariant;
  lRoot: OleVariant;
  lCsidl: Integer;
  lHwnd: Integer;
begin
  lShellWindows := CreateComObject(CLSID_ShellWindows) as IShellWindows;
  // Als VT_I4 doorgeven; een literal 0 zou als VT_I1 in de variant belanden.
  lCsidl := CSIDL_DESKTOP;
  lLocation := lCsidl;
  // lRoot blijft leeg (VT_EMPTY): een managed OleVariant start als Unassigned.
  lDispatch := lShellWindows.FindWindowSW(lLocation, lRoot, SWC_DESKTOP, lHwnd, SWFO_NEEDDISPATCH);
  if lDispatch = nil then
    raise EDesktopShell.Create(_(rsDesktopNotFound));
  lServiceProvider := lDispatch as IServiceProvider;
  OleCheck(lServiceProvider.QueryService(SID_STopLevelBrowser, IShellBrowser, lBrowser));
  OleCheck(lBrowser.QueryActiveShellView(lShellView));
  Result := lShellView as IFolderView;
end;

function TDesktopShell.GetFolderView: IFolderView;
begin
  if FFolderView = nil then
  begin
    FFolderView := AcquireFolderView;
  end;
  Result := FFolderView;
end;

procedure TDesktopShell.ResetView;
begin
  FFolderView := nil;
end;

function TDesktopShell.ReadIconsFrom(const AView: IFolderView): TArray<TDesktopIcon>;
var
  lItems: TArray<TViewItem>;
  i: Integer;
begin
  lItems := CollectViewItems(AView);
  try
    SetLength(Result, Length(lItems));
    for i := 0 to High(lItems) do
    begin
      Result[i] := lItems[i].Icon;
    end;
  finally
    FreeViewItems(lItems);
  end;
end;

function TDesktopShell.ReadViewFlagsFrom(const AView: IFolderView): TDesktopViewFlags;
var
  lView2: IFolderView2;
  lFlags: DWORD;
begin
  Result := Default(TDesktopViewFlags);
  lFlags := 0;
  if Supports(AView, IFolderView2, lView2) and Succeeded(lView2.GetCurrentFolderFlags(lFlags)) then
  begin
    Result.IsAutoArrange := (lFlags and FWF_AUTOARRANGE) <> 0;
    Result.IsSnapToGrid := (lFlags and FWF_SNAPTOGRID) <> 0;
  end
  else
  begin
    // Zonder IFolderView2 weten we alleen of automatisch schikken aanstaat.
    Result.IsAutoArrange := AView.GetAutoArrange = S_OK;
  end;
end;

function TDesktopShell.ApplyPositionsTo(const AView: IFolderView; const AIcons: TArray<TDesktopIcon>): TApplyResult;
var
  lItems: TArray<TViewItem>;
  lLookup: TDictionary<string, Integer>;
  lPidls: TArray<PItemIDList>;
  lPoints: TArray<TPoint>;
  lIcon: TDesktopIcon;
  lIndex: Integer;
  lCount: Integer;
  i: Integer;
begin
  Result := Default(TApplyResult);
  lItems := CollectViewItems(AView);
  lLookup := nil;
  try
    // Paden zijn op Windows niet hoofdlettergevoelig.
    lLookup := TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
    for i := 0 to High(lItems) do
    begin
      lLookup.AddOrSetValue(lItems[i].Icon.ParsingName, i);
    end;
    SetLength(lPidls, Length(AIcons));
    SetLength(lPoints, Length(AIcons));
    lCount := 0;
    for lIcon in AIcons do
    begin
      if not lLookup.TryGetValue(lIcon.ParsingName, lIndex) then
      begin
        Inc(Result.Missing);
        continue;
      end;
      if lItems[lIndex].Icon.Position = lIcon.Position then
      begin
        Inc(Result.Unchanged);
        continue;
      end;
      lPidls[lCount] := lItems[lIndex].Pidl;
      lPoints[lCount] := lIcon.Position;
      Inc(lCount);
    end;
    if lCount > 0 then
    begin
      // Alles in één aanroep: zo duwt een verplaatst icoon geen ander icoon weg
      // dat zelf nog verplaatst moet worden. apidl en apt zijn C-arrays.
      OleCheck(AView.SelectAndPositionItems(lCount, PItemIDList(@lPidls[0]), lPoints[0], SVSI_POSITIONITEM));
      Result.Moved := lCount;
    end;
  finally
    FreeAndNil(lLookup);
    FreeViewItems(lItems);
  end;
end;

function TDesktopShell.ReadIcons: TArray<TDesktopIcon>;
begin
  try
    Result := ReadIconsFrom(GetFolderView);
  except
    // De gecachte proxy kan dood zijn (Explorer herstart): één keer opnieuw ophalen.
    ResetView;
    Result := ReadIconsFrom(GetFolderView);
  end;
end;

function TDesktopShell.ReadViewFlags: TDesktopViewFlags;
begin
  try
    Result := ReadViewFlagsFrom(GetFolderView);
  except
    ResetView;
    Result := ReadViewFlagsFrom(GetFolderView);
  end;
end;

function TDesktopShell.ReadSpacingFrom(const AView: IFolderView): TSize;
var
  lSpacing: TPoint;
begin
  Result := TSize.Create(0, 0);
  lSpacing := Point(0, 0);
  if Succeeded(AView.GetSpacing(lSpacing)) then
  begin
    Result := TSize.Create(lSpacing.X, lSpacing.Y);
  end;
end;

function TDesktopShell.ReadSpacing: TSize;
begin
  try
    Result := ReadSpacingFrom(GetFolderView);
  except
    ResetView;
    Result := ReadSpacingFrom(GetFolderView);
  end;
end;

function TDesktopShell.ApplyPositions(const AIcons: TArray<TDesktopIcon>): TApplyResult;
begin
  try
    Result := ApplyPositionsTo(GetFolderView, AIcons);
  except
    ResetView;
    Result := ApplyPositionsTo(GetFolderView, AIcons);
  end;
end;

end.
