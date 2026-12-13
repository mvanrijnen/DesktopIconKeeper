unit IconKeeper.Data.Layouts;

(* Opgeslagen indelingen in %APPDATA%\DesktopIconKeeper\layouts.json:

    {
      "version": 1,
      "layouts": {
        "2560x1440@0,0/144P|1920x1080@2560,0/96": {
          "savedUtc": "2026-12-12T09:15:00.000Z",
          "description": "2560x1440 144 dpi (primair) + 1920x1080 96 dpi",
          "items": [ { "parsingName": "C:\\Users\\...\\Desktop\\a.txt", "displayName": "a", "x": 10, "y": 20 } ]
        }
      }
    }

  Tijden staan in UTC; omzetten naar lokale tijd gebeurt pas in de UI. *)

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
  end;

  /// <summary>layouts.json is onleesbaar.</summary>
  ELayoutStore = class(Exception);

  /// <summary>Alle opgeslagen indelingen, per configuratiesleutel.</summary>
  TLayoutStore = class
  private
    FFileName: string;
    FLayouts: TDictionary<string, TLayoutSnapshot>;
  public
    /// <summary>Maakt een lege store voor bestand AFileName.</summary>
    constructor Create(const AFileName: string);
    /// <summary>Geeft de store vrij.</summary>
    destructor Destroy; override;
    /// <summary>Leest het bestand; bestaat het niet, dan blijft de store leeg.</summary>
    procedure Load;
    /// <summary>Schrijft het bestand atomair weg.</summary>
    procedure Save;
    /// <summary>Zoekt de indeling voor AKey.</summary>
    function TryGetLayout(const AKey: string; out ALayout: TLayoutSnapshot): Boolean;
    /// <summary>True als er een indeling voor AKey is.</summary>
    function IsLayoutStored(const AKey: string): Boolean;
    /// <summary>Legt de indeling voor AKey vast (in het geheugen; roep daarna Save aan).</summary>
    procedure StoreLayout(const AKey, ADescription: string; const AIcons: TArray<TDesktopIcon>);
    /// <summary>Verwijdert de indeling voor AKey (in het geheugen; roep daarna Save aan).</summary>
    procedure DeleteLayout(const AKey: string);
    /// <summary>Alle indelingen, nieuwste eerst.</summary>
    function GetLayouts: TArray<TLayoutSnapshot>;
    /// <summary>Volledig pad van layouts.json.</summary>
    property FileName: string read FFileName;
  end;

implementation

uses
  System.DateUtils,
  System.Generics.Defaults,
  System.JSON,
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
  scJsonParsingName = 'parsingName';
  scJsonDisplayName = 'displayName';
  scJsonX = 'x';
  scJsonY = 'y';

resourcestring
  rsInvalidLayouts = 'Indelingenbestand %s is geen geldig JSON-object.';

function ParseIcon(const AObject: TJSONObject; out AIcon: TDesktopIcon): Boolean;
begin
  AIcon := Default(TDesktopIcon);
  Result := AObject.TryGetValue<string>(scJsonParsingName, AIcon.ParsingName)
    and AObject.TryGetValue<Integer>(scJsonX, AIcon.Position.X)
    and AObject.TryGetValue<Integer>(scJsonY, AIcon.Position.Y)
    and (AIcon.ParsingName <> '');
  AObject.TryGetValue<string>(scJsonDisplayName, AIcon.DisplayName);
end;

function ParseSnapshot(const AKey: string; const AObject: TJSONObject): TLayoutSnapshot;
var
  lSavedUtc: string;
  lItems: TJSONArray;
  lItem: TJSONValue;
  lIcon: TDesktopIcon;
  lIcons: TList<TDesktopIcon>;
begin
  Result := Default(TLayoutSnapshot);
  Result.Key := AKey;
  AObject.TryGetValue<string>(scJsonDescription, Result.Description);
  if AObject.TryGetValue<string>(scJsonSavedUtc, lSavedUtc) then
  begin
    Result.SavedUtc := ISO8601ToDate(lSavedUtc, True);
  end;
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
    Result.Icons := lIcons.ToArray;
  finally
    FreeAndNil(lIcons);
  end;
end;

function BuildSnapshotJson(const ASnapshot: TLayoutSnapshot): TJSONObject;
var
  lItems: TJSONArray;
  lItem: TJSONObject;
  lIcon: TDesktopIcon;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair(scJsonSavedUtc, DateToISO8601(ASnapshot.SavedUtc, True));
    Result.AddPair(scJsonDescription, ASnapshot.Description);
    lItems := TJSONArray.Create;
    Result.AddPair(scJsonItems, lItems);
    for lIcon in ASnapshot.Icons do
    begin
      lItem := TJSONObject.Create;
      lItems.AddElement(lItem);
      lItem.AddPair(scJsonParsingName, lIcon.ParsingName);
      lItem.AddPair(scJsonDisplayName, lIcon.DisplayName);
      lItem.AddPair(scJsonX, TJSONNumber.Create(lIcon.Position.X));
      lItem.AddPair(scJsonY, TJSONNumber.Create(lIcon.Position.Y));
    end;
  except
    FreeAndNil(Result);
    raise;
  end;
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

procedure TLayoutStore.Load;
var
  lValue: TJSONValue;
  lLayouts: TJSONObject;
  lPair: TJSONPair;
  lSnapshot: TLayoutSnapshot;
begin
  FLayouts.Clear;
  // Een save die tussen schrijven en hernoemen werd onderbroken: neem het .tmp-bestand over.
  TAtomicFile.RecoverInterruptedSave(FFileName);
  if not FileExists(FFileName) then
    exit;
  lValue := nil;
  try
    lValue := TJSONObject.ParseJSONValue(TAtomicFile.ReadText(FFileName));
    if not (lValue is TJSONObject) then
      raise ELayoutStore.CreateFmt(_(rsInvalidLayouts), [FFileName]);
    if TJSONObject(lValue).TryGetValue<TJSONObject>(scJsonLayouts, lLayouts) then
    begin
      for lPair in lLayouts do
      begin
        if lPair.JsonValue is TJSONObject then
        begin
          lSnapshot := ParseSnapshot(lPair.JsonString.Value, TJSONObject(lPair.JsonValue));
          FLayouts.AddOrSetValue(lSnapshot.Key, lSnapshot);
        end;
      end;
    end;
  finally
    FreeAndNil(lValue);
  end;
end;

procedure TLayoutStore.Save;
var
  lRoot: TJSONObject;
  lLayouts: TJSONObject;
  lSnapshot: TLayoutSnapshot;
begin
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
    TAtomicFile.WriteText(FFileName, lRoot.Format(cJsonIndent));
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
  lSnapshot.Key := AKey;
  lSnapshot.Description := ADescription;
  lSnapshot.SavedUtc := TTimeZone.Local.ToUniversalTime(Now);
  lSnapshot.Icons := Copy(AIcons);
  FLayouts.AddOrSetValue(AKey, lSnapshot);
end;

procedure TLayoutStore.DeleteLayout(const AKey: string);
begin
  FLayouts.Remove(AKey);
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
