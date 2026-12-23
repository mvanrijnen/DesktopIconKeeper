unit IconKeeper.Data.Layouts;

(* Opgeslagen indelingen in %APPDATA%\DesktopIconKeeper\layouts.json:

    {
      "version": 1,
      "layouts": {
        "2560x1440@0,0/144P|1920x1080@2560,0/96": {
          "savedUtc": "2026-12-12T09:15:00.000Z",
          "description": "2560x1440 144 dpi (primair) + 1920x1080 96 dpi",
          "items": [ { "parsingName": "C:\\Users\\...\\Desktop\\a.txt", "displayName": "a", "x": 10, "y": 20 } ],
          "previous": { "savedUtc": "...", "items": [ ... ] }
        }
      }
    }

  "previous" is de vorige versie van een indeling; die is er alleen als de indeling is vervangen zonder dat ze eerst
  was teruggezet (IsReplacementRisky).

  Tijden staan in UTC; omzetten naar lokale tijd gebeurt pas in de UI.

  Elke save bewaart de vorige versie als layouts.json.bak. Een ongeldig bestand wordt layouts.json.corrupt en de
  indelingen komen dan uit de .bak. Een bestand dat niet te openen is (vergrendeld), wordt vlak voor de volgende
  save alsnog gelezen en samengevoegd; lukt dat niet, dan mislukt de save en blijft het bestand zoals het is. *)

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  IconKeeper.Core.DesktopShell;

type
  /// <summary>Opgeslagen bureaublad-indeling voor één schermconfiguratie.</summary>
  TLayoutSnapshot = record
    Key: string;
    Description: string;
    SavedUtc: TDateTime;
    Icons: TArray<TDesktopIcon>;
    /// <summary>Vorige versie; leeg als die er niet is.</summary>
    PreviousIcons: TArray<TDesktopIcon>;
    PreviousUtc: TDateTime;
    /// <summary>True als er een vorige versie is.</summary>
    function IsPreviousAvailable: Boolean;
  end;

  /// <summary>layouts.json is onleesbaar.</summary>
  ELayoutStore = class(Exception);

  /// <summary>Alle opgeslagen indelingen, per configuratiesleutel.</summary>
  TLayoutStore = class
  private
    FFileName: string;
    FLayouts: TDictionary<string, TLayoutSnapshot>;
    /// <summary>Het bestand bestaat, maar was niet te openen: eerst alsnog lezen, dan pas overschrijven.</summary>
    FIsReadPending: Boolean;
    FIsSavePending: Boolean;
    function TryParse(const AText: string): Boolean;
    procedure ReadFile;
  public
    /// <summary>Maakt een lege store voor bestand AFileName.</summary>
    constructor Create(const AFileName: string);
    /// <summary>Geeft de store vrij.</summary>
    destructor Destroy; override;
    /// <summary>Leest het bestand; bestaat het niet, dan blijft de store leeg. Een ongeldig bestand geeft een
    /// ELayoutStore, nadat het opzij is gezet en de vorige versie (als die er is) is gelezen.</summary>
    procedure Load;
    /// <summary>Schrijft het bestand atomair weg en bewaart de vorige versie als .bak.</summary>
    procedure Save;
    /// <summary>Zoekt de indeling voor AKey.</summary>
    function TryGetLayout(const AKey: string; out ALayout: TLayoutSnapshot): Boolean;
    /// <summary>True als er een indeling voor AKey is.</summary>
    function IsLayoutStored(const AKey: string): Boolean;
    /// <summary>Legt de indeling voor AKey vast (in het geheugen; roep daarna Save aan). Een vorige versie blijft.</summary>
    procedure StoreLayout(const AKey, ADescription: string; const AIcons: TArray<TDesktopIcon>);
    /// <summary>Legt AIcons vast als vorige versie van de indeling voor AKey (in het geheugen).</summary>
    procedure StorePrevious(const AKey: string; const AIcons: TArray<TDesktopIcon>; const ASavedUtc: TDateTime);
    /// <summary>Wisselt de indeling voor AKey met haar vorige versie (in het geheugen); False als die er niet is.</summary>
    function SwapPrevious(const AKey: string): Boolean;
    /// <summary>True als AOld bewaard moet blijven wanneer ANew hem vervangt: er zijn iconen verplaatst terwijl AOld
    /// niet eerst is teruggezet (AIsUnconfirmed), of een groot deel van de iconen is ineens weg.</summary>
    class function IsReplacementRisky(const AOld, ANew: TArray<TDesktopIcon>; const AIsUnconfirmed: Boolean): Boolean; static;
    /// <summary>Verwijdert de indeling voor AKey (in het geheugen; roep daarna Save aan).</summary>
    procedure DeleteLayout(const AKey: string);
    /// <summary>Alle indelingen, nieuwste eerst.</summary>
    function GetLayouts: TArray<TLayoutSnapshot>;
    /// <summary>True als er wijzigingen in het geheugen staan die nog niet (met succes) zijn weggeschreven.</summary>
    property IsSavePending: Boolean read FIsSavePending;
    /// <summary>Volledig pad van layouts.json.</summary>
    property FileName: string read FFileName;
  end;

implementation

uses
  System.DateUtils,
  System.Generics.Defaults,
  System.JSON,
  System.Types,
  mvr.Core.Files,
  mvr.Core.Lang;

const
  cFileVersion = 1;
  cJsonIndent = 2;
  scJsonVersion = 'version';
  scJsonLayouts = 'layouts';
  scJsonSavedUtc = 'savedUtc';
  scJsonDescription = 'description';
  scJsonItems = 'items';
  scJsonPrevious = 'previous';
  scJsonParsingName = 'parsingName';
  scJsonDisplayName = 'displayName';
  scJsonX = 'x';
  scJsonY = 'y';
  scCorruptSuffix = '.corrupt';
  // Vanaf zoveel verdwenen iconen, en minstens de helft, is het bureaublad waarschijnlijk niet compleet uitgelezen.
  cMinMissingIcons = 3;

resourcestring
  rsInvalidLayouts = 'Indelingenbestand %s is ongeldig; bewaard als %s. Aantal indelingen uit de vorige versie: %d.';

function ParseIcon(const AObject: TJSONObject; out AIcon: TDesktopIcon): Boolean;
begin
  AIcon := Default(TDesktopIcon);
  Result := AObject.TryGetValue<string>(scJsonParsingName, AIcon.ParsingName)
    and AObject.TryGetValue<Integer>(scJsonX, AIcon.Position.X)
    and AObject.TryGetValue<Integer>(scJsonY, AIcon.Position.Y)
    and (AIcon.ParsingName <> '');
  AObject.TryGetValue<string>(scJsonDisplayName, AIcon.DisplayName);
end;

function ParseIcons(const AObject: TJSONObject): TArray<TDesktopIcon>;
var
  lItems: TJSONArray;
  lItem: TJSONValue;
  lIcon: TDesktopIcon;
  lIcons: TList<TDesktopIcon>;
begin
  lIcons := nil;
  try
    lIcons := TList<TDesktopIcon>.Create;
    if AObject.TryGetValue<TJSONArray>(scJsonItems, lItems) then
    begin
      for lItem in lItems do
      begin
        if (lItem is TJSONObject) and ParseIcon(TJSONObject(lItem), lIcon) then
        begin
          lIcons.Add(lIcon);
        end;
      end;
    end;
    Result := lIcons.ToArray;
  finally
    FreeAndNil(lIcons);
  end;
end;

{ Een ongeldige datum kost alleen de datum (0 = onbekend), niet de indeling. }
function ParseSavedUtc(const AObject: TJSONObject): TDateTime;
var
  lSavedUtc: string;
begin
  if not AObject.TryGetValue<string>(scJsonSavedUtc, lSavedUtc) or not TryISO8601ToDate(lSavedUtc, Result, True) then
  begin
    Result := 0;
  end;
end;

function ParseSnapshot(const AKey: string; const AObject: TJSONObject): TLayoutSnapshot;
var
  lPrevious: TJSONObject;
begin
  Result := Default(TLayoutSnapshot);
  Result.Key := AKey;
  AObject.TryGetValue<string>(scJsonDescription, Result.Description);
  Result.SavedUtc := ParseSavedUtc(AObject);
  Result.Icons := ParseIcons(AObject);
  if AObject.TryGetValue<TJSONObject>(scJsonPrevious, lPrevious) then
  begin
    Result.PreviousUtc := ParseSavedUtc(lPrevious);
    Result.PreviousIcons := ParseIcons(lPrevious);
  end;
end;

procedure AddIcons(const AObject: TJSONObject; const ASavedUtc: TDateTime; const AIcons: TArray<TDesktopIcon>);
var
  lItems: TJSONArray;
  lItem: TJSONObject;
  lIcon: TDesktopIcon;
begin
  AObject.AddPair(scJsonSavedUtc, DateToISO8601(ASavedUtc, True));
  lItems := TJSONArray.Create;
  AObject.AddPair(scJsonItems, lItems);
  for lIcon in AIcons do
  begin
    lItem := TJSONObject.Create;
    lItems.AddElement(lItem);
    lItem.AddPair(scJsonParsingName, lIcon.ParsingName);
    lItem.AddPair(scJsonDisplayName, lIcon.DisplayName);
    lItem.AddPair(scJsonX, TJSONNumber.Create(lIcon.Position.X));
    lItem.AddPair(scJsonY, TJSONNumber.Create(lIcon.Position.Y));
  end;
end;

function BuildSnapshotJson(const ASnapshot: TLayoutSnapshot): TJSONObject;
var
  lPrevious: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair(scJsonDescription, ASnapshot.Description);
    AddIcons(Result, ASnapshot.SavedUtc, ASnapshot.Icons);
    if ASnapshot.IsPreviousAvailable then
    begin
      lPrevious := TJSONObject.Create;
      Result.AddPair(scJsonPrevious, lPrevious);
      AddIcons(lPrevious, ASnapshot.PreviousUtc, ASnapshot.PreviousIcons);
    end;
  except
    FreeAndNil(Result);
    raise;
  end;
end;

{ TLayoutSnapshot }

function TLayoutSnapshot.IsPreviousAvailable: Boolean;
begin
  Result := Length(PreviousIcons) > 0;
end;

{ TLayoutStore }

constructor TLayoutStore.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FLayouts := TDictionary<string, TLayoutSnapshot>.Create;
end;

destructor TLayoutStore.Destroy;
begin
  FreeAndNil(FLayouts);
  inherited Destroy;
end;

{ Leest een tekstbestand; een ongeldige codering geeft een lege tekst (en dus ongeldige JSON). Een bestand dat niet
  te openen is, geeft een exception. }
function ReadTextOrEmpty(const AFileName: string): string;
begin
  try
    Result := TAtomicFile.ReadText(AFileName);
  except
    on EEncodingError do
    begin
      Result := '';
    end;
  end;
end;

function TLayoutStore.TryParse(const AText: string): Boolean;
var
  lValue: TJSONValue;
  lLayouts: TJSONObject;
  lPair: TJSONPair;
  lSnapshot: TLayoutSnapshot;
begin
  lValue := nil;
  try
    lValue := TJSONObject.ParseJSONValue(AText);
    Result := lValue is TJSONObject;
    if Result and TJSONObject(lValue).TryGetValue<TJSONObject>(scJsonLayouts, lLayouts) then
    begin
      for lPair in lLayouts do
      begin
        // Wat al in het geheugen staat is nieuwer (samenvoegen vlak voor een save).
        if (lPair.JsonValue is TJSONObject) and not FLayouts.ContainsKey(lPair.JsonString.Value) then
        begin
          lSnapshot := ParseSnapshot(lPair.JsonString.Value, TJSONObject(lPair.JsonValue));
          FLayouts.Add(lSnapshot.Key, lSnapshot);
        end;
      end;
    end;
  finally
    FreeAndNil(lValue);
  end;
end;

procedure TLayoutStore.ReadFile;
var
  lBackup: string;
  lCorrupt: string;
  lCount: Integer;
begin
  FIsReadPending := FileExists(FFileName);
  if not FIsReadPending then
    exit;
  if not TryParse(ReadTextOrEmpty(FFileName)) then
  begin
    lCorrupt := FFileName + scCorruptSuffix;
    TAtomicFile.ReplaceFile(FFileName, lCorrupt);
    FIsReadPending := False;
    lCount := FLayouts.Count;
    lBackup := FFileName + TAtomicFile.scBackupSuffix;
    if FileExists(lBackup) then
    begin
      TryParse(ReadTextOrEmpty(lBackup));
    end;
    if FLayouts.Count > lCount then
    begin
      // Meteen wegschrijven: zonder wijziging komt er geen save, en dan zou de volgende start leeg beginnen.
      Save;
    end;
    raise ELayoutStore.CreateFmt(_(rsInvalidLayouts), [FFileName, lCorrupt, FLayouts.Count - lCount]);
  end;
  FIsReadPending := False;
end;

procedure TLayoutStore.Load;
begin
  FLayouts.Clear;
  FIsSavePending := False;
  // Ruimt een onderbroken save op; een .tmp van een oudere versie wordt overgenomen als het bestand zelf ontbreekt.
  TAtomicFile.RecoverInterruptedSave(FFileName);
  ReadFile;
end;

procedure TLayoutStore.Save;
var
  lRoot: TJSONObject;
  lLayouts: TJSONObject;
  lSnapshot: TLayoutSnapshot;
begin
  if FIsReadPending then
  begin
    try
      ReadFile;
    except
      on ELayoutStore do
      begin
        // Ongeldig: het bestand is opzij gezet, dus schrijven kan veilig.
      end;
    end;
  end;
  lRoot := nil;
  try
    lRoot := TJSONObject.Create;
    lRoot.AddPair(scJsonVersion, TJSONNumber.Create(cFileVersion));
    lLayouts := TJSONObject.Create;
    lRoot.AddPair(scJsonLayouts, lLayouts);
    for lSnapshot in GetLayouts do
    begin
      lLayouts.AddPair(lSnapshot.Key, BuildSnapshotJson(lSnapshot));
    end;
    TAtomicFile.WriteText(FFileName, lRoot.Format(cJsonIndent), True);
    FIsSavePending := False;
  finally
    FreeAndNil(lRoot);
  end;
end;

function TLayoutStore.TryGetLayout(const AKey: string; out ALayout: TLayoutSnapshot): Boolean;
begin
  Result := FLayouts.TryGetValue(AKey, ALayout);
end;

function TLayoutStore.IsLayoutStored(const AKey: string): Boolean;
begin
  Result := FLayouts.ContainsKey(AKey);
end;

procedure TLayoutStore.StoreLayout(const AKey, ADescription: string; const AIcons: TArray<TDesktopIcon>);
var
  lSnapshot: TLayoutSnapshot;
begin
  // Een vorige versie die er al is, blijft staan.
  if not FLayouts.TryGetValue(AKey, lSnapshot) then
  begin
    lSnapshot := Default(TLayoutSnapshot);
  end;
  lSnapshot.Key := AKey;
  lSnapshot.Description := ADescription;
  lSnapshot.SavedUtc := TTimeZone.Local.ToUniversalTime(Now);
  lSnapshot.Icons := Copy(AIcons);
  FLayouts.AddOrSetValue(AKey, lSnapshot);
  FIsSavePending := True;
end;

procedure TLayoutStore.StorePrevious(const AKey: string; const AIcons: TArray<TDesktopIcon>;
  const ASavedUtc: TDateTime);
var
  lSnapshot: TLayoutSnapshot;
begin
  if not FLayouts.TryGetValue(AKey, lSnapshot) then
    exit;
  lSnapshot.PreviousIcons := Copy(AIcons);
  lSnapshot.PreviousUtc := ASavedUtc;
  FLayouts.AddOrSetValue(AKey, lSnapshot);
  FIsSavePending := True;
end;

function TLayoutStore.SwapPrevious(const AKey: string): Boolean;
var
  lOld: TLayoutSnapshot;
  lNew: TLayoutSnapshot;
begin
  Result := FLayouts.TryGetValue(AKey, lOld) and lOld.IsPreviousAvailable;
  if not Result then
    exit;
  lNew := lOld;
  lNew.Icons := lOld.PreviousIcons;
  lNew.SavedUtc := lOld.PreviousUtc;
  lNew.PreviousIcons := lOld.Icons;
  lNew.PreviousUtc := lOld.SavedUtc;
  FLayouts.AddOrSetValue(AKey, lNew);
  FIsSavePending := True;
end;

class function TLayoutStore.IsReplacementRisky(const AOld, ANew: TArray<TDesktopIcon>;
  const AIsUnconfirmed: Boolean): Boolean;
var
  lNew: TDictionary<string, TPoint>;
  lIcon: TDesktopIcon;
  lPosition: TPoint;
  lMoved: Integer;
  lMissing: Integer;
begin
  lMoved := 0;
  lMissing := 0;
  lNew := nil;
  try
    lNew := TDictionary<string, TPoint>.Create(TIStringComparer.Ordinal);
    for lIcon in ANew do
    begin
      lNew.AddOrSetValue(lIcon.ParsingName, lIcon.Position);
    end;
    for lIcon in AOld do
    begin
      if not lNew.TryGetValue(lIcon.ParsingName, lPosition) then
      begin
        Inc(lMissing);
      end
      else if lPosition <> lIcon.Position then
      begin
        Inc(lMoved);
      end;
    end;
  finally
    FreeAndNil(lNew);
  end;
  Result := (AIsUnconfirmed and (lMoved > 0))
    or ((lMissing >= cMinMissingIcons) and (lMissing * 2 >= Length(AOld)));
end;

procedure TLayoutStore.DeleteLayout(const AKey: string);
begin
  FLayouts.Remove(AKey);
  FIsSavePending := True;
end;

function TLayoutStore.GetLayouts: TArray<TLayoutSnapshot>;
begin
  Result := FLayouts.Values.ToArray;
  TArray.Sort<TLayoutSnapshot>(Result, TComparer<TLayoutSnapshot>.Construct(
    function(const ALeft, ARight: TLayoutSnapshot): Integer
    begin
      Result := CompareDateTime(ARight.SavedUtc, ALeft.SavedUtc);
    end));
end;

end.
