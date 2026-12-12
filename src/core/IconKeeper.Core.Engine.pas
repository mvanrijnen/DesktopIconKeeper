unit IconKeeper.Core.Engine;

{ Detectie-engine (state machine).

  Windows meldt een resolutiewissel pas als hij al gebeurd is en Explorer de
  iconen al verschoven heeft. Daarom ligt er altijd een actuele snapshot klaar:

    Monitoring  Elke tick: sleutel bepalen. Gelijk aan de vorige -> posities
                uitlezen en alleen bij een verschil opslaan.
    Settling    Sleutel gewijzigd (of WM_DISPLAYCHANGE, unlock, reconnect, herstart
                van Explorer): niets opslaan, wachten tot Explorer klaar is met
                herschikken. Daarna herstellen als er een snapshot voor de nieuwe
                sleutel is, anders verder naar Monitoring.
    Verifying   Na de controle-wachttijd opnieuw uitlezen; heeft Explorer nog
                geschoven, dan nog een poging (tot MaxRestoreAttempts).
    Cooldown    Rustperiode na een herstel, zodat er geen tussenstand wordt vastgelegd.

  Tijdens lock of disconnect (FIsSessionActive = False) gebeurt er niets. Buiten
  Monitoring tikt de timer snel, zodat de wachttijden in ms kloppen.

  Explorer-aanroepen zijn cross-process COM: tijdens zo'n aanroep pompt de STA
  berichten, dus WM_DISPLAYCHANGE kan binnenkomen terwijl we midden in een tick
  zitten. Dat wordt dan uitgesteld tot de tick klaar is (FIsChangePending).

  Verschoven schermen (FindCurrentLayout): is er geen indeling voor de exacte
  sleutel, dan geldt een indeling waarvan elk scherm hooguit ShiftMarginPx
  verschoven is als die van deze opstelling; de posities worden dan per scherm
  omgerekend (TDisplayConfiguration.TranslatePoint). De eerstvolgende save legt
  hem onder de nieuwe sleutel vast en verwijdert de oude, zodat er per
  opstelling één indeling blijft. }

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ExtCtrls,
  IconKeeper.Core.DesktopShell,
  IconKeeper.Core.DisplayConfig,
  IconKeeper.Core.Log,
  IconKeeper.Data.Layouts,
  IconKeeper.Data.Settings;

type
  {$SCOPEDENUMS ON}
  /// <summary>Toestand van de engine.</summary>
  TEngineState = (Monitoring, Settling, Verifying, Cooldown);
  /// <summary>Soort melding voor de gebruiker.</summary>
  TNotifyKind = (Info, Warning);
  {$SCOPEDENUMS OFF}

  /// <summary>Melding voor de gebruiker (de tray toont hem als balloon).</summary>
  TEngineNotifyEvent = procedure(Sender: TObject; const AKind: TNotifyKind; const ATitle, AText: string) of object;

  /// <summary>Bewaakt de schermconfiguratie en de iconposities, slaat op en herstelt.</summary>
  TDetectionEngine = class
  private
    FSettings: TAppSettings;
    FStore: TLayoutStore;
    FLog: TLogger;
    FShell: TDesktopShell;
    FTimer: TTimer;
    FState: TEngineState;
    FCurrentKey: string;
    FCurrentConfiguration: TDisplayConfiguration;
    FDeadline: UInt64;
    FRestoreAttempts: Integer;
    FMovedInCycle: Integer;
    FConsecutiveErrors: Integer;
    FIsBusy: Boolean;
    FIsChangePending: Boolean;
    FPendingReason: string;
    FIsSessionActive: Boolean;
    FLastError: string;
    FOnStatusChanged: TNotifyEvent;
    FOnNotify: TEngineNotifyEvent;
    function GetPaused: Boolean;
    procedure SetPaused(const AValue: Boolean);
    function GetCurrentSavedUtc: TDateTime;
    function GetCurrentDescription: string;
    function GetCurrentLayoutKey: string;
    function FindCurrentLayout(out ALayout: TLayoutSnapshot; out AShift: Integer): Boolean;
    procedure LogShiftedLayout(const ALayout: TLayoutSnapshot; const AShift: Integer);
    procedure HandleTimer(Sender: TObject);
    procedure RunGuarded(const AContext: string; const AAction: TProc);
    procedure ProcessTick;
    procedure ProcessPendingChange;
    procedure HandleConfigurationChange(const AReason: string);
    function UpdateConfiguration: Boolean;
    procedure BeginSettle(const AReason: string);
    procedure FinishSettle;
    procedure PerformRestore(const ALayout: TLayoutSnapshot);
    procedure VerifyRestore;
    procedure EnterMonitoring;
    procedure EnterCooldown;
    procedure CaptureIfChanged;
    procedure StoreIcons(const AIcons: TArray<TDesktopIcon>; const AReason: string);
    procedure ExecuteSaveNow;
    procedure ExecuteRestoreNow;
    procedure SetDeadline(const ADelayMs: Integer);
    function IsDeadlinePassed: Boolean;
    procedure UpdateTimerInterval;
    procedure LogError(const AContext: string; const AError: Exception);
    procedure DoStatusChanged;
    procedure DoNotify(const AKind: TNotifyKind; const ATitle, AText: string);
  public
    /// <summary>Maakt de engine; ASettings, AStore en ALog blijven van de aanroeper.</summary>
    constructor Create(const ASettings: TAppSettings; const AStore: TLayoutStore; const ALog: TLogger);
    /// <summary>Stopt de timer en geeft de shell-toegang vrij.</summary>
    destructor Destroy; override;
    /// <summary>Bepaalt de huidige configuratie en start de timer (eerst een rustperiode, geen herstel).</summary>
    procedure Start;
    /// <summary>Neemt gewijzigde instellingen over (timerinterval).</summary>
    procedure ApplySettings;
    /// <summary>WM_DISPLAYCHANGE / WM_DPICHANGED: direct een rustperiode met herstel starten.</summary>
    procedure NotifyDisplayChange(const AReason: string);
    /// <summary>Lock of disconnect: niets meer opslaan tot de sessie terug is.</summary>
    procedure NotifySessionSuspended(const AReason: string);
    /// <summary>Unlock of reconnect: behandelen als mogelijke configuratiewijziging.</summary>
    procedure NotifySessionResumed(const AReason: string);
    /// <summary>Explorer is herstart: view opnieuw ophalen en als configuratiewijziging behandelen.</summary>
    procedure NotifyShellRestarted;
    /// <summary>De huidige indeling direct opslaan voor de huidige configuratie.</summary>
    procedure SaveNow;
    /// <summary>De opgeslagen indeling van de huidige configuratie direct terugzetten.</summary>
    procedure RestoreNow;
    /// <summary>Verwijdert de indeling voor AKey en schrijft het bestand weg.</summary>
    procedure DeleteLayout(const AKey: string);
    /// <summary>True als er een snapshot voor de huidige configuratie is.</summary>
    function IsRestoreAvailable: Boolean;
    /// <summary>Huidige toestand.</summary>
    property State: TEngineState read FState;
    /// <summary>Sleutel van de huidige configuratie.</summary>
    property CurrentKey: string read FCurrentKey;
    /// <summary>Leesbare omschrijving van de huidige configuratie.</summary>
    property CurrentDescription: string read GetCurrentDescription;
    /// <summary>UTC-tijd van de snapshot voor de huidige configuratie; 0 als die er niet is.</summary>
    property CurrentSavedUtc: TDateTime read GetCurrentSavedUtc;
    /// <summary>Sleutel van de opgeslagen indeling die bij de huidige configuratie hoort (exact of binnen
    /// de marge verschoven); leeg als er geen is.</summary>
    property CurrentLayoutKey: string read GetCurrentLayoutKey;
    /// <summary>False tijdens lock of disconnect.</summary>
    property SessionActive: Boolean read FIsSessionActive;
    /// <summary>Automatische detectie gepauzeerd (wordt in de instellingen bewaard door de aanroeper).</summary>
    property Paused: Boolean read GetPaused write SetPaused;
    /// <summary>Toestand, configuratie of laatste save is veranderd.</summary>
    property OnStatusChanged: TNotifyEvent read FOnStatusChanged write FOnStatusChanged;
    /// <summary>Melding voor de gebruiker.</summary>
    property OnNotify: TEngineNotifyEvent read FOnNotify write FOnNotify;
  end;

implementation

uses
  IconKeeper.Core.Lang,
  Winapi.Windows,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Types;

const
  cFastTickMs = 250;
  cMaxConsecutiveErrors = 5;
  scErrorFormat = '%s: %s (%s)';

resourcestring
  rsReasonKeyChanged = 'Schermconfiguratie gewijzigd';
  rsReasonShellRestarted = 'Explorer is herstart';
  rsContextTick = 'Detectie';
  rsContextSave = 'Nu opslaan';
  rsContextRestore = 'Nu herstellen';
  rsLogStarted = 'Engine gestart; configuratie: %s  [%s]';
  rsLogConfigurationChanged = 'Configuratie gewijzigd naar: %s  [%s]';
  rsLogSettle = '%s; rustperiode %d ms (%s).';
  rsLogNoSnapshot = 'Geen opgeslagen indeling voor deze configuratie; de huidige indeling wordt de basis.';
  rsLogAutoArrange = 'Automatisch schikken staat aan; herstel overgeslagen.';
  rsLogRestoreAttempt = 'Herstelpoging %d/%d: %d verplaatst, %d al goed, %d niet meer aanwezig (uitlijnen op raster: %s).';
  rsLogVerified = 'Indeling bevestigd na %d poging(en); in totaal %d icoon/iconen verplaatst.';
  rsLogDrift = 'Explorer heeft nog %d icoon/iconen verschoven; nieuwe poging.';
  rsLogGivenUp = 'Na %d poging(en) wijken nog %d icoon/iconen af; herstel gestopt.';
  rsLogSaved = 'Indeling opgeslagen (%s): %d iconen; %s.';
  rsLogDeleted = 'Indeling verwijderd: %s  [%s]';
  rsLogSuspended = 'Sessie inactief (%s); opslaan gepauzeerd.';
  rsLogPaused = 'Automatische detectie gepauzeerd.';
  rsLogResumedDetection = 'Automatische detectie hervat.';
  rsLogTooManyErrors = 'Te veel fouten achter elkaar; terug naar bewaken.';
  rsLogShifted = 'Geen indeling voor de exacte opstelling; die van een opstelling met schermen tot %d px verschoven gebruikt (%s), posities per scherm omgerekend.';
  rsLogReplaced = 'Indeling van de verschoven opstelling vervangen: %s';
  rsShiftedSummary = 'schermen verschoven';
  rsLogItemMoved = '  verplaatst: %s (%d,%d) -> (%d,%d)';
  rsLogItemAdded = '  nieuw: %s (%d,%d)';
  rsLogItemRemoved = '  weg: %s';
  rsChangeSummary = '%d verplaatst, %d nieuw, %d weg';
  rsFirstSnapshot = 'eerste snapshot';
  rsReasonAutomatic = 'automatisch, %s';
  rsReasonManual = 'handmatig';
  rsYes = 'aan';
  rsNo = 'uit';
  rsNotifyAutoArrangeTitle = 'Automatisch schikken staat aan';
  rsNotifyAutoArrangeText = 'Zet "Automatisch schikken" uit (rechtsklik op het bureaublad > Beeld) om indelingen te kunnen herstellen.';
  rsNotifyRestoredTitle = 'Bureaublad hersteld';
  rsNotifyRestoredText = 'Indeling voor %s teruggezet (%d icoon/iconen).';
  rsNotifyPartialTitle = 'Herstel onvolledig';
  rsNotifyPartialText = 'Na %d poging(en) staan nog %d icoon/iconen anders dan opgeslagen.';
  rsNotifySavedTitle = 'Indeling opgeslagen';
  rsNotifySavedText = '%d iconen opgeslagen voor %s.';
  rsNotifyNoIconsTitle = 'Niets opgeslagen';
  rsNotifyNoIconsText = 'Er zijn geen bureaublad-iconen gevonden.';
  rsNotifyNoSnapshotTitle = 'Geen indeling';
  rsNotifyNoSnapshotText = 'Er is nog geen indeling opgeslagen voor %s.';

function CreatePositionLookup(const AIcons: TArray<TDesktopIcon>): TDictionary<string, TPoint>;
var
  lIcon: TDesktopIcon;
begin
  Result := TDictionary<string, TPoint>.Create(TIStringComparer.Ordinal);
  for lIcon in AIcons do
  begin
    Result.AddOrSetValue(lIcon.ParsingName, lIcon.Position);
  end;
end;

{ Aantal iconen uit ATarget dat nu op een andere plek staat. Items die er niet
  meer zijn tellen niet mee, nieuwe items ook niet. }
function CountDrift(const ATarget, ACurrent: TArray<TDesktopIcon>): Integer;
var
  lLookup: TDictionary<string, TPoint>;
  lIcon: TDesktopIcon;
  lPosition: TPoint;
begin
  Result := 0;
  lLookup := nil;
  try
    lLookup := CreatePositionLookup(ACurrent);
    for lIcon in ATarget do
    begin
      if lLookup.TryGetValue(lIcon.ParsingName, lPosition) and (lPosition <> lIcon.Position) then
      begin
        Inc(Result);
      end;
    end;
  finally
    FreeAndNil(lLookup);
  end;
end;

{ Vergelijkt oud en nieuw; schrijft de verschillen naar het log en geeft een
  samenvatting terug. Resultaat False = geen enkel verschil. }
function DescribeChanges(const AOld, ANew: TArray<TDesktopIcon>; const ALog: TLogger; out ASummary: string): Boolean;
var
  lOld: TDictionary<string, TPoint>;
  lNew: TDictionary<string, TPoint>;
  lIcon: TDesktopIcon;
  lPosition: TPoint;
  lMoved: Integer;
  lAdded: Integer;
  lRemoved: Integer;
begin
  lMoved := 0;
  lAdded := 0;
  lRemoved := 0;
  lOld := nil;
  lNew := nil;
  try
    lOld := CreatePositionLookup(AOld);
    lNew := CreatePositionLookup(ANew);
    for lIcon in ANew do
    begin
      if not lOld.TryGetValue(lIcon.ParsingName, lPosition) then
      begin
        Inc(lAdded);
        if ALog <> nil then
        begin
          ALog.Info(_(rsLogItemAdded), [lIcon.DisplayName, lIcon.Position.X, lIcon.Position.Y]);
        end;
      end
      else if lPosition <> lIcon.Position then
      begin
        Inc(lMoved);
        if ALog <> nil then
        begin
          ALog.Info(_(rsLogItemMoved), [lIcon.DisplayName, lPosition.X, lPosition.Y, lIcon.Position.X, lIcon.Position.Y]);
        end;
      end;
    end;
    for lIcon in AOld do
    begin
      if not lNew.ContainsKey(lIcon.ParsingName) then
      begin
        Inc(lRemoved);
        if ALog <> nil then
        begin
          ALog.Info(_(rsLogItemRemoved), [lIcon.DisplayName]);
        end;
      end;
    end;
  finally
    FreeAndNil(lNew);
    FreeAndNil(lOld);
  end;
  ASummary := Format(_(rsChangeSummary), [lMoved, lAdded, lRemoved]);
  Result := (lMoved + lAdded + lRemoved) > 0;
end;

{ TDetectionEngine }

constructor TDetectionEngine.Create(const ASettings: TAppSettings; const AStore: TLayoutStore; const ALog: TLogger);
begin
  inherited Create;
  FSettings := ASettings;
  FStore := AStore;
  FLog := ALog;
  FShell := TDesktopShell.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.OnTimer := HandleTimer;
  FState := TEngineState.Monitoring;
  FIsSessionActive := True;
end;

destructor TDetectionEngine.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FShell);
  inherited Destroy;
end;

function TDetectionEngine.GetPaused: Boolean;
begin
  Result := FSettings.Paused;
end;

procedure TDetectionEngine.SetPaused(const AValue: Boolean);
begin
  if FSettings.Paused = AValue then
    exit;
  FSettings.Paused := AValue;
  if AValue then
  begin
    FLog.Info(_(rsLogPaused));
    EnterMonitoring;
  end
  else
  begin
    FLog.Info(_(rsLogResumedDetection));
    UpdateConfiguration;
    // Eerst een rustperiode: de gebruiker heeft net iets gedaan, leg dat niet halverwege vast.
    EnterCooldown;
  end;
  DoStatusChanged;
end;

function TDetectionEngine.GetCurrentSavedUtc: TDateTime;
var
  lLayout: TLayoutSnapshot;
  lShift: Integer;
begin
  Result := 0;
  if FindCurrentLayout(lLayout, lShift) then
  begin
    Result := lLayout.SavedUtc;
  end;
end;

function TDetectionEngine.GetCurrentDescription: string;
begin
  // Steeds opnieuw opbouwen: de omschrijving volgt zo een taalwissel.
  Result := FCurrentConfiguration.BuildDescription;
end;

function TDetectionEngine.GetCurrentLayoutKey: string;
var
  lLayout: TLayoutSnapshot;
  lShift: Integer;
begin
  Result := '';
  if FindCurrentLayout(lLayout, lShift) then
  begin
    Result := lLayout.Key;
  end;
end;

function TDetectionEngine.FindCurrentLayout(out ALayout: TLayoutSnapshot; out AShift: Integer): Boolean;
var
  lCandidate: TLayoutSnapshot;
  lStored: TDisplayConfiguration;
  lMap: TArray<Integer>;
  lBestMap: TArray<Integer>;
  lBestStored: TDisplayConfiguration;
  lShift: Integer;
  i: Integer;
begin
  AShift := 0;
  Result := (FCurrentKey <> '') and FStore.TryGetLayout(FCurrentKey, ALayout);
  if Result or (FCurrentKey = '') or (FSettings.ShiftMarginPx <= 0) then
    exit;
  // Nieuwste eerst: bij een gelijke verschuiving wint de recentste indeling.
  AShift := MaxInt;
  for lCandidate in FStore.GetLayouts do
  begin
    if TDisplayConfiguration.TryParseKey(lCandidate.Key, lStored)
      and FCurrentConfiguration.TryMatch(lStored, FSettings.ShiftMarginPx, lMap, lShift) and (lShift < AShift) then
    begin
      ALayout := lCandidate;
      AShift := lShift;
      lBestMap := lMap;
      lBestStored := lStored;
      Result := True;
    end;
  end;
  if not Result then
  begin
    AShift := 0;
    exit;
  end;
  ALayout.Icons := Copy(ALayout.Icons);
  for i := 0 to High(ALayout.Icons) do
  begin
    ALayout.Icons[i].Position := FCurrentConfiguration.TranslatePoint(lBestStored, lBestMap, ALayout.Icons[i].Position);
  end;
end;

procedure TDetectionEngine.LogShiftedLayout(const ALayout: TLayoutSnapshot; const AShift: Integer);
begin
  if not SameStr(ALayout.Key, FCurrentKey) then
  begin
    FLog.Info(_(rsLogShifted), [AShift, ALayout.Key]);
  end;
end;

procedure TDetectionEngine.Start;
begin
  UpdateConfiguration;
  FLog.Info(_(rsLogStarted), [CurrentDescription, FCurrentKey]);
  // Bij het starten niet herstellen: Explorer kan bij het aanmelden nog bezig zijn,
  // en wat er nu staat is wat de gebruiker het laatst zag. Wel eerst even rust.
  EnterCooldown;
  FTimer.Enabled := True;
  DoStatusChanged;
end;

procedure TDetectionEngine.ApplySettings;
begin
  UpdateTimerInterval;
end;

procedure TDetectionEngine.HandleTimer(Sender: TObject);
begin
  RunGuarded(_(rsContextTick), ProcessTick);
end;

procedure TDetectionEngine.RunGuarded(const AContext: string; const AAction: TProc);
begin
  // Herintreden (timer of menu tijdens een COM-aanroep naar Explorer) wordt overgeslagen.
  if FIsBusy then
    exit;
  FIsBusy := True;
  try
    try
      AAction();
      FConsecutiveErrors := 0;
      FLastError := '';
    except
      on E: Exception do
      begin
        LogError(AContext, E);
        Inc(FConsecutiveErrors);
        if FState <> TEngineState.Monitoring then
        begin
          if FConsecutiveErrors >= cMaxConsecutiveErrors then
          begin
            FLog.Warning(_(rsLogTooManyErrors));
            FConsecutiveErrors := 0;
            EnterCooldown;
          end
          else
          begin
            // Explorer is waarschijnlijk (nog) niet klaar: rustiger opnieuw proberen.
            SetDeadline(FSettings.DetectionIntervalMs);
          end;
        end;
      end;
    end;
  finally
    FIsBusy := False;
  end;
  ProcessPendingChange;
  DoStatusChanged;
end;

procedure TDetectionEngine.ProcessPendingChange;
begin
  if not FIsChangePending then
    exit;
  FIsChangePending := False;
  HandleConfigurationChange(FPendingReason);
end;

procedure TDetectionEngine.ProcessTick;
begin
  if not FIsSessionActive then
    exit;
  if UpdateConfiguration then
  begin
    if Paused then
    begin
      EnterMonitoring;
    end
    else
    begin
      BeginSettle(_(rsReasonKeyChanged));
    end;
    exit;
  end;
  if FCurrentKey = '' then
    exit;
  case FState of
    TEngineState.Monitoring:
      begin
        if not Paused then
        begin
          CaptureIfChanged;
        end;
      end;
    TEngineState.Settling:
      begin
        if IsDeadlinePassed then
        begin
          FinishSettle;
        end;
      end;
    TEngineState.Verifying:
      begin
        if IsDeadlinePassed then
        begin
          VerifyRestore;
        end;
      end;
    TEngineState.Cooldown:
      begin
        if IsDeadlinePassed then
        begin
          EnterMonitoring;
        end;
      end;
  end;
end;

function TDetectionEngine.UpdateConfiguration: Boolean;
var
  lConfiguration: TDisplayConfiguration;
  lKey: string;
  lIsFirst: Boolean;
begin
  lConfiguration := TDisplayConfiguration.Capture;
  lKey := lConfiguration.BuildKey;
  // Een lege sleutel (geen actieve monitor, bijvoorbeeld midden in een RDP-wissel) negeren.
  Result := (lKey <> '') and not SameStr(lKey, FCurrentKey);
  if not Result then
    exit;
  lIsFirst := FCurrentKey = '';
  FCurrentKey := lKey;
  FCurrentConfiguration := lConfiguration;
  if not lIsFirst then
  begin
    FLog.Info(_(rsLogConfigurationChanged), [CurrentDescription, FCurrentKey]);
  end;
end;

procedure TDetectionEngine.HandleConfigurationChange(const AReason: string);
begin
  UpdateConfiguration;
  if FCurrentKey = '' then
    exit;
  if Paused or not FIsSessionActive then
  begin
    EnterMonitoring;
    exit;
  end;
  BeginSettle(AReason);
  DoStatusChanged;
end;

procedure TDetectionEngine.BeginSettle(const AReason: string);
begin
  FState := TEngineState.Settling;
  FRestoreAttempts := 0;
  FMovedInCycle := 0;
  SetDeadline(FSettings.SettleDelayMs);
  UpdateTimerInterval;
  FLog.Info(_(rsLogSettle), [AReason, FSettings.SettleDelayMs, CurrentDescription]);
end;

procedure TDetectionEngine.FinishSettle;
var
  lLayout: TLayoutSnapshot;
  lShift: Integer;
begin
  if not FindCurrentLayout(lLayout, lShift) then
  begin
    FLog.Info(_(rsLogNoSnapshot));
    EnterMonitoring;
    exit;
  end;
  LogShiftedLayout(lLayout, lShift);
  PerformRestore(lLayout);
end;

procedure TDetectionEngine.PerformRestore(const ALayout: TLayoutSnapshot);
var
  lFlags: TDesktopViewFlags;
  lResult: TApplyResult;
  lSnap: string;
begin
  lFlags := FShell.ReadViewFlags;
  if lFlags.IsAutoArrange then
  begin
    FLog.Warning(_(rsLogAutoArrange));
    DoNotify(TNotifyKind.Warning, _(rsNotifyAutoArrangeTitle), _(rsNotifyAutoArrangeText));
    EnterCooldown;
    exit;
  end;
  if lFlags.IsSnapToGrid then
  begin
    lSnap := _(rsYes);
  end
  else
  begin
    lSnap := _(rsNo);
  end;
  Inc(FRestoreAttempts);
  lResult := FShell.ApplyPositions(ALayout.Icons);
  Inc(FMovedInCycle, lResult.Moved);
  FLog.Info(_(rsLogRestoreAttempt), [FRestoreAttempts, FSettings.MaxRestoreAttempts, lResult.Moved, lResult.Unchanged, lResult.Missing, lSnap]);
  FState := TEngineState.Verifying;
  SetDeadline(FSettings.VerifyDelayMs);
  UpdateTimerInterval;
end;

procedure TDetectionEngine.VerifyRestore;
var
  lLayout: TLayoutSnapshot;
  lDrift: Integer;
  lShift: Integer;
begin
  if not FindCurrentLayout(lLayout, lShift) then
  begin
    EnterCooldown;
    exit;
  end;
  lDrift := CountDrift(lLayout.Icons, FShell.ReadIcons);
  if lDrift = 0 then
  begin
    FLog.Info(_(rsLogVerified), [FRestoreAttempts, FMovedInCycle]);
    if FMovedInCycle > 0 then
    begin
      DoNotify(TNotifyKind.Info, _(rsNotifyRestoredTitle), Format(_(rsNotifyRestoredText), [CurrentDescription, FMovedInCycle]));
    end;
    EnterCooldown;
    exit;
  end;
  if FRestoreAttempts < FSettings.MaxRestoreAttempts then
  begin
    FLog.Info(_(rsLogDrift), [lDrift]);
    PerformRestore(lLayout);
    exit;
  end;
  FLog.Warning(_(rsLogGivenUp), [FRestoreAttempts, lDrift]);
  DoNotify(TNotifyKind.Warning, _(rsNotifyPartialTitle), Format(_(rsNotifyPartialText), [FRestoreAttempts, lDrift]));
  EnterCooldown;
end;

procedure TDetectionEngine.EnterMonitoring;
begin
  FState := TEngineState.Monitoring;
  UpdateTimerInterval;
end;

procedure TDetectionEngine.EnterCooldown;
begin
  FState := TEngineState.Cooldown;
  SetDeadline(FSettings.SettleDelayMs);
  UpdateTimerInterval;
end;

procedure TDetectionEngine.CaptureIfChanged;
var
  lKey: string;
  lIcons: TArray<TDesktopIcon>;
  lLayout: TLayoutSnapshot;
  lSummary: string;
  lShift: Integer;
begin
  lKey := FCurrentKey;
  lIcons := FShell.ReadIcons;
  // Sleutel na het uitlezen opnieuw bepalen. Is hij intussen gewijzigd, dan kan
  // Explorer al geschoven hebben en is dit een tussenstand: niet opslaan.
  if FIsChangePending or (FState <> TEngineState.Monitoring) or not SameStr(TDisplayConfiguration.Capture.BuildKey, lKey) then
    exit;
  // Een lege view betekent dat Explorer (nog) niet klaar is: nooit een lege indeling vastleggen.
  if Length(lIcons) = 0 then
    exit;
  if FindCurrentLayout(lLayout, lShift) then
  begin
    // Bij geen enkel verschil logt DescribeChanges ook niets. Een indeling van een verschoven
    // opstelling wordt wel opnieuw vastgelegd, onder de sleutel van deze opstelling.
    if not DescribeChanges(lLayout.Icons, lIcons, FLog, lSummary) then
    begin
      if SameStr(lLayout.Key, lKey) then
        exit;
      lSummary := _(rsShiftedSummary);
    end;
  end
  else
  begin
    lSummary := _(rsFirstSnapshot);
  end;
  StoreIcons(lIcons, Format(_(rsReasonAutomatic), [lSummary]));
end;

procedure TDetectionEngine.StoreIcons(const AIcons: TArray<TDesktopIcon>; const AReason: string);
var
  lLayout: TLayoutSnapshot;
  lShift: Integer;
begin
  // Een indeling van een verschoven opstelling gaat op in die van deze opstelling: één per opstelling.
  if FindCurrentLayout(lLayout, lShift) and not SameStr(lLayout.Key, FCurrentKey) then
  begin
    FStore.DeleteLayout(lLayout.Key);
    FLog.Info(_(rsLogReplaced), [lLayout.Key]);
  end;
  FStore.StoreLayout(FCurrentKey, CurrentDescription, AIcons);
  FStore.Save;
  FLog.Info(_(rsLogSaved), [CurrentDescription, Length(AIcons), AReason]);
end;

procedure TDetectionEngine.SaveNow;
begin
  RunGuarded(_(rsContextSave), ExecuteSaveNow);
end;

procedure TDetectionEngine.ExecuteSaveNow;
var
  lIcons: TArray<TDesktopIcon>;
begin
  UpdateConfiguration;
  lIcons := FShell.ReadIcons;
  if Length(lIcons) = 0 then
  begin
    DoNotify(TNotifyKind.Warning, _(rsNotifyNoIconsTitle), _(rsNotifyNoIconsText));
    exit;
  end;
  StoreIcons(lIcons, _(rsReasonManual));
  // Handmatig opslaan = de gebruiker is tevreden; een lopend herstel heeft geen zin meer.
  EnterMonitoring;
  DoNotify(TNotifyKind.Info, _(rsNotifySavedTitle), Format(_(rsNotifySavedText), [Length(lIcons), CurrentDescription]));
end;

procedure TDetectionEngine.RestoreNow;
begin
  RunGuarded(_(rsContextRestore), ExecuteRestoreNow);
end;

procedure TDetectionEngine.ExecuteRestoreNow;
var
  lLayout: TLayoutSnapshot;
  lShift: Integer;
begin
  UpdateConfiguration;
  if not FindCurrentLayout(lLayout, lShift) then
  begin
    DoNotify(TNotifyKind.Warning, _(rsNotifyNoSnapshotTitle), Format(_(rsNotifyNoSnapshotText), [CurrentDescription]));
    exit;
  end;
  LogShiftedLayout(lLayout, lShift);
  FRestoreAttempts := 0;
  FMovedInCycle := 0;
  PerformRestore(lLayout);
end;

procedure TDetectionEngine.DeleteLayout(const AKey: string);
var
  lLayout: TLayoutSnapshot;
begin
  if not FStore.TryGetLayout(AKey, lLayout) then
    exit;
  FStore.DeleteLayout(AKey);
  FStore.Save;
  FLog.Info(_(rsLogDeleted), [lLayout.Description, AKey]);
  DoStatusChanged;
end;

function TDetectionEngine.IsRestoreAvailable: Boolean;
begin
  Result := GetCurrentLayoutKey <> '';
end;

procedure TDetectionEngine.NotifyDisplayChange(const AReason: string);
begin
  if FIsBusy then
  begin
    FIsChangePending := True;
    FPendingReason := AReason;
    exit;
  end;
  HandleConfigurationChange(AReason);
end;

procedure TDetectionEngine.NotifySessionSuspended(const AReason: string);
begin
  FIsSessionActive := False;
  FLog.Info(_(rsLogSuspended), [AReason]);
  EnterMonitoring;
  DoStatusChanged;
end;

procedure TDetectionEngine.NotifySessionResumed(const AReason: string);
begin
  FIsSessionActive := True;
  NotifyDisplayChange(AReason);
end;

procedure TDetectionEngine.NotifyShellRestarted;
begin
  FShell.ResetView;
  NotifyDisplayChange(_(rsReasonShellRestarted));
end;

procedure TDetectionEngine.SetDeadline(const ADelayMs: Integer);
begin
  FDeadline := GetTickCount64 + UInt64(ADelayMs);
end;

function TDetectionEngine.IsDeadlinePassed: Boolean;
begin
  Result := GetTickCount64 >= FDeadline;
end;

procedure TDetectionEngine.UpdateTimerInterval;
var
  lInterval: Cardinal;
begin
  if FState = TEngineState.Monitoring then
  begin
    lInterval := FSettings.DetectionIntervalMs;
  end
  else
  begin
    lInterval := cFastTickMs;
  end;
  if FTimer.Interval <> lInterval then
  begin
    FTimer.Interval := lInterval;
  end;
end;

procedure TDetectionEngine.LogError(const AContext: string; const AError: Exception);
var
  lMessage: string;
begin
  lMessage := Format(scErrorFormat, [AContext, AError.Message, AError.ClassName]);
  // Dezelfde fout elke tick herhalen vervuilt het log alleen maar.
  if SameStr(lMessage, FLastError) then
    exit;
  FLastError := lMessage;
  FLog.Error(lMessage);
end;

procedure TDetectionEngine.DoStatusChanged;
begin
  if Assigned(FOnStatusChanged) then
  begin
    FOnStatusChanged(Self);
  end;
end;

procedure TDetectionEngine.DoNotify(const AKind: TNotifyKind; const ATitle, AText: string);
begin
  if Assigned(FOnNotify) then
  begin
    FOnNotify(Self, AKind, ATitle, AText);
  end;
end;

end.
