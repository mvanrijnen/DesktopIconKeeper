unit IconKeeper.UI.TrayForm;

{ Onzichtbaar hoofdformulier: eigenaar van tray-icoon, popupmenu en engine, en
  ontvanger van de systeemberichten (WM_DISPLAYCHANGE, WM_DPICHANGED,
  WM_WTSSESSION_CHANGE en TaskbarCreated). Volledig in code, geen .dfm. }

interface

uses
  Winapi.Messages,
  Winapi.Windows,
  System.Classes,
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  mvr.Core.CallbackGuard,
  mvr.Core.Log,
  mvr.Core.UpdateCheck,
  IconKeeper.Core.Engine,
  IconKeeper.Data.Layouts,
  IconKeeper.Data.Settings;

type
  /// <summary>Verborgen hoofdformulier met tray-icoon.</summary>
  TTrayForm = class(TForm)
  private
    FSettings: TAppSettings;
    FStore: TLayoutStore;
    FLog: TLogger;
    FEngine: TDetectionEngine;
    FTrayIcon: TTrayIcon;
    FPopupMenu: TPopupMenu;
    FTaskbarCreatedMessage: Cardinal;
    FMenuKeys: TArray<string>;
    FIsSettingsOpen: Boolean;
    FUpdateTimer: TTimer;
    /// <summary>Geldig zolang het formulier leeft; een achtergrondthread levert zijn resultaat alleen af als dat zo is.</summary>
    FUpdateGuard: ICallbackGuard;
    FIsUpdateCheckRunning: Boolean;
    FAvailableRelease: TReleaseInfo;
    FIsUpdateBalloon: Boolean;
    procedure InitializeStorage;
    procedure BuildUpdateTimer;
    procedure StartUpdateCheck(const AIsInteractive: Boolean);
    procedure FinishUpdateCheck(const AIsOk: Boolean; const ARelease: TReleaseInfo; const AError: string; const AIsInteractive: Boolean);
    procedure OpenReleasePage(const AUrl: string);
    function GetTodayText: string;
    procedure BuildTrayIcon;
    procedure LoadTrayIconImage;
    function AddMenuItem(const AParent: TMenuItem; const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
    procedure AddSeparator(const AParent: TMenuItem);
    procedure AddLayoutsMenu(const AParent: TMenuItem);
    procedure UpdateTrayHint;
    procedure ApplyUiPreferences;
    function DescribeLayout(const ALayout: TLayoutSnapshot): string;
    procedure SaveSettings;
    function FormatLocalTime(const AUtc: TDateTime): string;
    procedure HandleSessionChange(const AEvent: WPARAM);
    procedure HandleTaskbarCreated;
    procedure HandlePopup(Sender: TObject);
    procedure HandleTrayDblClick(Sender: TObject);
    procedure HandleSaveNow(Sender: TObject);
    procedure HandleRestoreNow(Sender: TObject);
    procedure HandleLayoutRestore(Sender: TObject);
    procedure HandlePreviousRestore(Sender: TObject);
    procedure HandleLayoutDelete(Sender: TObject);
    procedure HandlePauseToggle(Sender: TObject);
    procedure HandleSettings(Sender: TObject);
    procedure HandleAutostartToggle(Sender: TObject);
    procedure HandleOpenLog(Sender: TObject);
    procedure HandleCheckForUpdates(Sender: TObject);
    procedure HandleOpenNewVersion(Sender: TObject);
    procedure HandleUpdateTimer(Sender: TObject);
    procedure HandleBalloonClick(Sender: TObject);
    procedure HandleExit(Sender: TObject);
    procedure HandleEngineStatus(Sender: TObject);
    procedure HandleEngineNotify(Sender: TObject; const AKind: TNotifyKind; const ATitle, AText: string);
    procedure HandleApplicationException(Sender: TObject; E: Exception);
  protected
    /// <summary>Registreert voor sessiemeldingen zodra het venster bestaat.</summary>
    procedure CreateWnd; override;
    /// <summary>Meldt de sessiemeldingen weer af.</summary>
    procedure DestroyWnd; override;
    /// <summary>Vangt de systeemberichten op voor de engine.</summary>
    procedure WndProc(var AMessage: TMessage); override;
  public
    /// <summary>Maakt het formulier zonder .dfm en start de engine.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Stopt de engine en ruimt alles op.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.ShellAPI,
  Winapi.WTSApi32,
  System.DateUtils,
  System.IOUtils,
  mvr.Core.Files,
  mvr.Core.Lang,
  mvr.Core.Version,
  mvr.UI.Theme,
  mvr.Win.Autostart,
  mvr.Win.Shell,
  mvr.Win.UpdateCheck,
  IconKeeper.Core.DisplayConfig,
  IconKeeper.UI.SettingsForm;

const
  // WM_WTSSESSION_CHANGE-codes (wParam); de varianten in Winapi.Windows zijn deprecated.
  cWtsConsoleConnect = $1;
  cWtsConsoleDisconnect = $2;
  cWtsRemoteConnect = $3;
  cWtsRemoteDisconnect = $4;
  cWtsSessionLock = $7;
  cWtsSessionUnlock = $8;
  // Icoon 34 in shell32.dll is het bureaublad-icoon.
  cDesktopIconIndex = 34;
  cSmallIconSize = 16;
  scShellIconLibrary = 'shell32.dll';
  scTaskbarCreated = 'TaskbarCreated';
  scLayoutsFile = 'layouts.json';
  scSettingsFile = 'settings.json';
  scLogFile = 'DesktopIconKeeper.log';
  // Map onder %APPDATA% met de bestanden hierboven.
  scDataFolderName = 'DesktopIconKeeper';
  // Naam van de waarde onder HKCU\...\CurrentVersion\Run; de installers schrijven dezelfde.
  scAutostartValue = 'DesktopIconKeeper';
  // Repository van de releases voor de versiecontrole, en de User-Agent die GitHub eist.
  scRepoOwner = 'mvanrijnen';
  scRepoName = 'DesktopIconKeeper';
  scUserAgent = 'DesktopIconKeeper';
  scTimeFormat = 'dd-mm-yyyy hh:nn';
  scMenuLayoutFormat = '%s   (%s)';
  scHintSeparator = sLineBreak;
  // WM_SETTINGCHANGE met deze lParam: de app-modus (licht/donker) van Windows is gewijzigd.
  scImmersiveColorSet = 'ImmersiveColorSet';
  // Eerste versiecontrole een minuut na het starten (bij het aanmelden is het netwerk vaak nog niet klaar),
  // daarna elk uur kijken of die van vandaag al gedaan is: de app draait vaak weken achter elkaar.
  cFirstUpdateCheckMs = 60 * 1000;
  cUpdateCheckIntervalMs = 60 * 60 * 1000;
  scDateFormat = 'yyyy-mm-dd';

resourcestring
  rsAppName = 'DesktopIconKeeper';
  rsMenuSaveNow = 'Nu opslaan (huidige configuratie)';
  rsMenuRestoreNow = 'Nu herstellen (huidige configuratie)';
  rsMenuLayouts = 'Opgeslagen indelingen';
  rsMenuNoLayouts = '(geen)';
  rsMenuRestore = 'Herstellen';
  rsMenuRestorePrevious = 'Vorige versie herstellen (%s)';
  rsMenuDelete = 'Verwijderen';
  rsMenuWatching = 'Automatisch bewaken';
  rsMenuSettings = 'Instellingen...';
  rsMenuAutostart = 'Starten met Windows';
  rsMenuOpenLog = 'Logbestand openen';
  rsMenuCheckForUpdates = 'Controleren op updates...';
  rsMenuNewVersion = 'Nieuwe versie %s downloaden...';
  rsUpdateAvailableTitle = 'Nieuwe versie beschikbaar';
  rsUpdateAvailableBalloon = 'DesktopIconKeeper %s is beschikbaar (u hebt %s). Klik hier om de downloadpagina te openen.';
  rsUpdateAvailableAsk = 'Versie %s van DesktopIconKeeper is beschikbaar (u hebt %s).';
  rsUpdateOpenPage = 'De downloadpagina openen? Er wordt niets automatisch gedownload of geïnstalleerd.';
  rsUpdateUpToDate = 'U hebt de nieuwste versie (%s).';
  rsUpdateFailed = 'Controleren op een nieuwe versie is mislukt: %s';
  rsLogUpdateFailed = 'Versiecontrole mislukt: %s';
  rsLogUpdateResult = 'Versiecontrole: nieuwste %s, deze %s';
  rsMenuExit = 'Afsluiten';
  rsHintLastSave = 'Laatste save: %s';
  rsHintNoSave = 'Nog geen indeling opgeslagen';
  rsHintPaused = 'Gepauzeerd';
  rsHintSuspended = 'Sessie vergrendeld/losgekoppeld';
  rsConfirmDelete = 'Indeling "%s" verwijderen?';
  rsNoLogFile = 'Er is nog geen logbestand (%s).';
  rsReasonDisplayChange = 'WM_DISPLAYCHANGE';
  rsReasonDpiChanged = 'WM_DPICHANGED';
  rsReasonUnlock = 'Sessie ontgrendeld';
  rsReasonReconnect = 'Sessie opnieuw verbonden';
  rsReasonLock = 'vergrendeld';
  rsReasonDisconnect = 'losgekoppeld';
  rsLogStartupError = 'Kan %s niet lezen: %s';
  rsLogUnhandled = 'Onverwachte fout: %s (%s)';
  rsLogAutostartError = 'Starten met Windows wijzigen mislukt: %s';
  rsLogExplorerRestarted = 'TaskbarCreated ontvangen: tray-icoon opnieuw toegevoegd.';
  rsLogStopped = 'DesktopIconKeeper gestopt.';

{ TTrayForm }

constructor TTrayForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  FUpdateGuard := NewCallbackGuard;
  BorderStyle := bsNone;
  SetBounds(0, 0, 0, 0);
  FTaskbarCreatedMessage := RegisterWindowMessage(scTaskbarCreated);
  InitializeStorage;
  // Taal en thema vóór het eerste venster: een stijlwissel later maakt vensters opnieuw aan.
  ApplyUiPreferences;
  Application.OnException := HandleApplicationException;
  BuildTrayIcon;
  FEngine := TDetectionEngine.Create(FSettings, FStore, FLog);
  FEngine.OnStatusChanged := HandleEngineStatus;
  FEngine.OnNotify := HandleEngineNotify;
  // Venster nu aanmaken, anders komen WM_DISPLAYCHANGE en sessiemeldingen nergens aan.
  HandleNeeded;
  FEngine.Start;
  BuildUpdateTimer;
end;

destructor TTrayForm.Destroy;
begin
  // Een versiecontrole die nog loopt, levert haar resultaat niet meer af.
  FUpdateGuard.Invalidate;
  if FUpdateTimer <> nil then
  begin
    FUpdateTimer.Enabled := False;
  end;
  if FTrayIcon <> nil then
  begin
    FTrayIcon.Visible := False;
  end;
  FreeAndNil(FEngine);
  if FLog <> nil then
  begin
    FLog.Info(_(rsLogStopped));
  end;
  FreeAndNil(FStore);
  FreeAndNil(FSettings);
  FreeAndNil(FLog);
  inherited Destroy;
end;

{ Volledig pad van een bestand in %APPDATA%\DesktopIconKeeper (de map wordt aangemaakt). }
function GetDataFile(const AFileName: string): string;
begin
  Result := TPath.Combine(TAppPaths.RoamingDataDir(scDataFolderName), AFileName);
end;

procedure TTrayForm.InitializeStorage;
begin
  FLog := TLogger.Create(GetDataFile(scLogFile));
  FSettings := TAppSettings.Create(GetDataFile(scSettingsFile));
  try
    FSettings.Load;
  except
    on E: Exception do
    begin
      FLog.Error(_(rsLogStartupError), [FSettings.FileName, E.Message]);
    end;
  end;
  FLog.Enabled := FSettings.LoggingEnabled;
  FStore := TLayoutStore.Create(GetDataFile(scLayoutsFile));
  try
    FStore.Load;
  except
    on E: Exception do
    begin
      // De store zet een ongeldig bestand opzij en overschrijft een vergrendeld bestand niet ongelezen.
      FLog.Error(_(rsLogStartupError), [FStore.FileName, E.Message]);
    end;
  end;
end;

procedure TTrayForm.BuildTrayIcon;
begin
  FPopupMenu := TPopupMenu.Create(Self);
  FPopupMenu.AutoHotkeys := maManual;
  FPopupMenu.OnPopup := HandlePopup;
  FTrayIcon := TTrayIcon.Create(Self);
  FTrayIcon.PopupMenu := FPopupMenu;
  FTrayIcon.OnDblClick := HandleTrayDblClick;
  FTrayIcon.OnBalloonClick := HandleBalloonClick;
  FTrayIcon.Hint := _(rsAppName);
  LoadTrayIconImage;
  FTrayIcon.Visible := True;
end;

procedure TTrayForm.LoadTrayIconImage;
var
  lLarge: HICON;
  lSmall: HICON;
begin
  lLarge := 0;
  lSmall := 0;
  if ExtractIconEx(PChar(scShellIconLibrary), cDesktopIconIndex, lLarge, lSmall, 1) = 0 then
  begin
    FTrayIcon.Icon.Handle := CopyIcon(LoadIcon(0, IDI_APPLICATION));
    exit;
  end;
  // Bij een hogere systeem-DPI is het grote icoon scherper dan een opgeschaald 16px-icoon.
  if (GetSystemMetrics(SM_CXSMICON) > cSmallIconSize) and (lLarge <> 0) then
  begin
    FTrayIcon.Icon.Handle := lLarge;
    if lSmall <> 0 then
    begin
      DestroyIcon(lSmall);
    end;
  end
  else
  begin
    FTrayIcon.Icon.Handle := lSmall;
    if lLarge <> 0 then
    begin
      DestroyIcon(lLarge);
    end;
  end;
end;

procedure TTrayForm.CreateWnd;
begin
  inherited CreateWnd;
  WTSRegisterSessionNotification(WindowHandle, NOTIFY_FOR_THIS_SESSION);
end;

procedure TTrayForm.DestroyWnd;
begin
  // WindowHandle i.p.v. Handle: Handle zou tijdens het afbreken een nieuw venster maken.
  WTSUnRegisterSessionNotification(WindowHandle);
  inherited DestroyWnd;
end;

procedure TTrayForm.WndProc(var AMessage: TMessage);
begin
  if FEngine <> nil then
  begin
    if (FTaskbarCreatedMessage <> 0) and (Cardinal(AMessage.Msg) = FTaskbarCreatedMessage) then
    begin
      HandleTaskbarCreated;
    end
    else
    begin
      case AMessage.Msg of
        WM_DISPLAYCHANGE:
          begin
            FEngine.NotifyDisplayChange(_(rsReasonDisplayChange));
          end;
        WM_DPICHANGED:
          begin
            FEngine.NotifyDisplayChange(_(rsReasonDpiChanged));
          end;
        WM_WTSSESSION_CHANGE:
          begin
            HandleSessionChange(AMessage.WParam);
          end;
        WM_SETTINGCHANGE:
          begin
            // Thema Systeem volgt een wissel van de Windows-app-modus terwijl de app draait.
            if (AMessage.LParam <> 0) and SameText(PChar(AMessage.LParam), scImmersiveColorSet)
              and (UiThemeFromName(FSettings.Theme) = TUiTheme.System) then
            begin
              ApplyTheme(TUiTheme.System);
            end;
          end;
      end;
    end;
  end;
  inherited WndProc(AMessage);
end;

procedure TTrayForm.HandleSessionChange(const AEvent: WPARAM);
begin
  case AEvent of
    cWtsSessionLock:
      begin
        FEngine.NotifySessionSuspended(_(rsReasonLock));
      end;
    cWtsRemoteDisconnect, cWtsConsoleDisconnect:
      begin
        FEngine.NotifySessionSuspended(_(rsReasonDisconnect));
      end;
    cWtsSessionUnlock:
      begin
        FEngine.NotifySessionResumed(_(rsReasonUnlock));
      end;
    cWtsRemoteConnect, cWtsConsoleConnect:
      begin
        FEngine.NotifySessionResumed(_(rsReasonReconnect));
      end;
  end;
  UpdateTrayHint;
end;

procedure TTrayForm.HandleTaskbarCreated;
begin
  // Explorer is herstart: de gecachte desktop-view is dood. Het tray-icoon voegt TTrayIcon zelf opnieuw toe; Visible
  // hier omzetten geeft een exception als de shell het icoon niet meer kent, en dan blijft het icoon weg.
  FLog.Info(_(rsLogExplorerRestarted));
  FEngine.NotifyShellRestarted;
  UpdateTrayHint;
end;

function TTrayForm.AddMenuItem(const AParent: TMenuItem; const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FPopupMenu);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  AParent.Add(Result);
end;

procedure TTrayForm.AddSeparator(const AParent: TMenuItem);
begin
  AddMenuItem(AParent, cLineCaption, nil);
end;

procedure TTrayForm.AddLayoutsMenu(const AParent: TMenuItem);
var
  lRoot: TMenuItem;
  lLayoutItem: TMenuItem;
  lItem: TMenuItem;
  lLayouts: TArray<TLayoutSnapshot>;
  lIsCurrent: Boolean;
  lCurrentKey: string;
  i: Integer;
begin
  lRoot := AddMenuItem(AParent, _(rsMenuLayouts), nil);
  lLayouts := FStore.GetLayouts;
  SetLength(FMenuKeys, Length(lLayouts));
  if Length(lLayouts) = 0 then
  begin
    lItem := AddMenuItem(lRoot, _(rsMenuNoLayouts), nil);
    lItem.Enabled := False;
    exit;
  end;
  lCurrentKey := FEngine.CurrentLayoutKey;
  for i := 0 to High(lLayouts) do
  begin
    FMenuKeys[i] := lLayouts[i].Key;
    // Exact deze opstelling, of een opstelling met schermen binnen de marge verschoven.
    lIsCurrent := SameStr(lLayouts[i].Key, lCurrentKey);
    lLayoutItem := AddMenuItem(lRoot, Format(scMenuLayoutFormat, [DescribeLayout(lLayouts[i]), FormatLocalTime(lLayouts[i].SavedUtc)]), nil);
    lLayoutItem.Checked := lIsCurrent;
    lItem := AddMenuItem(lLayoutItem, _(rsMenuRestore), HandleLayoutRestore);
    lItem.Tag := i;
    lItem.Enabled := lIsCurrent;
    if lLayouts[i].IsPreviousAvailable then
    begin
      lItem := AddMenuItem(lLayoutItem, Format(_(rsMenuRestorePrevious), [FormatLocalTime(lLayouts[i].PreviousUtc)]),
        HandlePreviousRestore);
      lItem.Tag := i;
      lItem.Enabled := lIsCurrent;
    end;
    lItem := AddMenuItem(lLayoutItem, _(rsMenuDelete), HandleLayoutDelete);
    lItem.Tag := i;
  end;
end;

procedure TTrayForm.HandlePopup(Sender: TObject);
var
  lItems: TMenuItem;
  lItem: TMenuItem;
begin
  lItems := FPopupMenu.Items;
  lItems.Clear;
  if FAvailableRelease.Version <> '' then
  begin
    AddMenuItem(lItems, Format(_(rsMenuNewVersion), [FAvailableRelease.Version]), HandleOpenNewVersion);
    AddSeparator(lItems);
  end;
  lItem := AddMenuItem(lItems, _(rsMenuSaveNow), HandleSaveNow);
  lItem.Default := True;
  lItem := AddMenuItem(lItems, _(rsMenuRestoreNow), HandleRestoreNow);
  lItem.Enabled := FEngine.IsRestoreAvailable;
  AddLayoutsMenu(lItems);
  AddSeparator(lItems);
  lItem := AddMenuItem(lItems, _(rsMenuWatching), HandlePauseToggle);
  // Vinkje = aan, net als "Starten met Windows" ("gepauzeerd" met vinkje was dubbelzinnig).
  lItem.Checked := not FEngine.Paused;
  lItem := AddMenuItem(lItems, _(rsMenuSettings), HandleSettings);
  lItem.Enabled := not FIsSettingsOpen;
  lItem := AddMenuItem(lItems, _(rsMenuAutostart), HandleAutostartToggle);
  lItem.Checked := TAutostart.IsEnabled(scAutostartValue);
  AddMenuItem(lItems, _(rsMenuOpenLog), HandleOpenLog);
  lItem := AddMenuItem(lItems, _(rsMenuCheckForUpdates), HandleCheckForUpdates);
  lItem.Enabled := not FIsUpdateCheckRunning;
  AddSeparator(lItems);
  AddMenuItem(lItems, _(rsMenuExit), HandleExit);
end;

function TTrayForm.DescribeLayout(const ALayout: TLayoutSnapshot): string;
var
  lConfiguration: TDisplayConfiguration;
begin
  // Uit de sleutel opbouwen, zodat de omschrijving in de actieve taal staat; anders de opgeslagen tekst.
  if TDisplayConfiguration.TryParseKey(ALayout.Key, lConfiguration) then
  begin
    Result := lConfiguration.BuildDescription;
  end
  else
  begin
    Result := ALayout.Description;
  end;
end;

procedure TTrayForm.ApplyUiPreferences;
begin
  SetUiLanguage(ResolveLanguageCode(UiLanguageFromName(FSettings.Language)));
  ApplyTheme(UiThemeFromName(FSettings.Theme));
end;

function TTrayForm.FormatLocalTime(const AUtc: TDateTime): string;
begin
  Result := FormatDateTime(scTimeFormat, TTimeZone.Local.ToLocalTime(AUtc));
end;

procedure TTrayForm.UpdateTrayHint;
var
  lHint: string;
  lSavedUtc: TDateTime;
begin
  lHint := _(rsAppName) + scHintSeparator + FEngine.CurrentDescription + scHintSeparator;
  lSavedUtc := FEngine.CurrentSavedUtc;
  if lSavedUtc > 0 then
  begin
    lHint := lHint + Format(_(rsHintLastSave), [FormatLocalTime(lSavedUtc)]);
  end
  else
  begin
    lHint := lHint + _(rsHintNoSave);
  end;
  if not FEngine.SessionActive then
  begin
    lHint := lHint + scHintSeparator + _(rsHintSuspended);
  end
  else if FEngine.Paused then
  begin
    lHint := lHint + scHintSeparator + _(rsHintPaused);
  end;
  // TTrayIcon kapt zelf af op de 127 tekens van NOTIFYICONDATA.szTip.
  if FTrayIcon.Hint <> lHint then
  begin
    FTrayIcon.Hint := lHint;
  end;
end;

procedure TTrayForm.SaveSettings;
begin
  try
    FSettings.Save;
  except
    on E: Exception do
    begin
      FLog.Error(_(rsLogStartupError), [FSettings.FileName, E.Message]);
    end;
  end;
end;

procedure TTrayForm.HandleTrayDblClick(Sender: TObject);
begin
  FEngine.SaveNow;
end;

procedure TTrayForm.HandleSaveNow(Sender: TObject);
begin
  FEngine.SaveNow;
end;

procedure TTrayForm.HandleRestoreNow(Sender: TObject);
begin
  FEngine.RestoreNow;
end;

procedure TTrayForm.HandleLayoutRestore(Sender: TObject);
var
  lIndex: Integer;
begin
  lIndex := (Sender as TMenuItem).Tag;
  if (lIndex < 0) or (lIndex > High(FMenuKeys)) then
    exit;
  // Herstellen kan alleen voor de configuratie die nu actief is.
  if SameStr(FMenuKeys[lIndex], FEngine.CurrentLayoutKey) then
  begin
    FEngine.RestoreNow;
  end;
end;

procedure TTrayForm.HandlePreviousRestore(Sender: TObject);
var
  lIndex: Integer;
begin
  lIndex := (Sender as TMenuItem).Tag;
  if (lIndex < 0) or (lIndex > High(FMenuKeys)) then
    exit;
  if SameStr(FMenuKeys[lIndex], FEngine.CurrentLayoutKey) then
  begin
    FEngine.RestorePrevious;
  end;
end;

procedure TTrayForm.HandleLayoutDelete(Sender: TObject);
var
  lIndex: Integer;
  lLayout: TLayoutSnapshot;
begin
  lIndex := (Sender as TMenuItem).Tag;
  if (lIndex < 0) or (lIndex > High(FMenuKeys)) then
    exit;
  if not FStore.TryGetLayout(FMenuKeys[lIndex], lLayout) then
    exit;
  if Application.MessageBox(PChar(Format(_(rsConfirmDelete), [lLayout.Description])), PChar(_(rsAppName)), MB_YESNO or MB_ICONQUESTION) <> IDYES then
    exit;
  FEngine.DeleteLayout(lLayout.Key);
end;

procedure TTrayForm.HandlePauseToggle(Sender: TObject);
begin
  FEngine.Paused := not FEngine.Paused;
  SaveSettings;
end;

procedure TTrayForm.HandleSettings(Sender: TObject);
begin
  if FIsSettingsOpen then
    exit;
  FIsSettingsOpen := True;
  try
    if TSettingsForm.Execute(FSettings) then
    begin
      SaveSettings;
      FLog.Enabled := FSettings.LoggingEnabled;
      FEngine.ApplySettings;
      ApplyUiPreferences;
      UpdateTrayHint;
    end;
  finally
    FIsSettingsOpen := False;
  end;
end;

procedure TTrayForm.HandleAutostartToggle(Sender: TObject);
begin
  try
    TAutostart.SetEnabled(scAutostartValue, not TAutostart.IsEnabled(scAutostartValue));
  except
    on E: Exception do
    begin
      FLog.Error(_(rsLogAutostartError), [E.Message]);
      HandleEngineNotify(Self, TNotifyKind.Warning, _(rsAppName), Format(_(rsLogAutostartError), [E.Message]));
    end;
  end;
end;

procedure TTrayForm.HandleOpenLog(Sender: TObject);
begin
  if not FileExists(FLog.FileName) then
  begin
    HandleEngineNotify(Self, TNotifyKind.Info, _(rsAppName), Format(_(rsNoLogFile), [FLog.FileName]));
    exit;
  end;
  TShellHelper.OpenFile(FLog.FileName);
end;

procedure TTrayForm.BuildUpdateTimer;
begin
  FUpdateTimer := TTimer.Create(Self);
  FUpdateTimer.Interval := cFirstUpdateCheckMs;
  FUpdateTimer.OnTimer := HandleUpdateTimer;
  FUpdateTimer.Enabled := True;
end;

function TTrayForm.GetTodayText: string;
begin
  Result := FormatDateTime(scDateFormat, Date);
end;

procedure TTrayForm.HandleUpdateTimer(Sender: TObject);
begin
  FUpdateTimer.Interval := cUpdateCheckIntervalMs;
  // Hooguit één geslaagde controle per dag; een mislukte wordt het volgende uur opnieuw geprobeerd.
  if FSettings.CheckForUpdates and not SameStr(FSettings.LastUpdateCheck, GetTodayText) then
  begin
    StartUpdateCheck(False);
  end;
end;

procedure TTrayForm.HandleCheckForUpdates(Sender: TObject);
begin
  StartUpdateCheck(True);
end;

procedure TTrayForm.StartUpdateCheck(const AIsInteractive: Boolean);
var
  lGuard: ICallbackGuard;
begin
  if FIsUpdateCheckRunning then
    exit;
  FIsUpdateCheckRunning := True;
  // De closures houden de guard levend (lGuard, nooit het veld van Self), ook als het formulier al weg is.
  lGuard := FUpdateGuard;
  TThread.CreateAnonymousThread(
    procedure
    var
      lIsOk: Boolean;
      lRelease: TReleaseInfo;
      lError: string;
    begin
      lIsOk := TWinUpdateCheck.FetchLatestRelease(TGitHubRepo.Create(scRepoOwner, scRepoName), scUserAgent,
        lRelease, lError);
      TThread.Queue(nil,
        procedure
        begin
          if lGuard.IsValid then
          begin
            FinishUpdateCheck(lIsOk, lRelease, lError, AIsInteractive);
          end;
        end);
    end).Start;
end;

procedure TTrayForm.FinishUpdateCheck(const AIsOk: Boolean; const ARelease: TReleaseInfo; const AError: string; const AIsInteractive: Boolean);
var
  lCurrent: string;
begin
  FIsUpdateCheckRunning := False;
  if not AIsOk then
  begin
    FLog.Warning(_(rsLogUpdateFailed), [AError]);
    if AIsInteractive then
    begin
      Application.MessageBox(PChar(Format(_(rsUpdateFailed), [AError])), PChar(_(rsAppName)), MB_OK or MB_ICONWARNING);
    end;
    exit;
  end;
  FSettings.LastUpdateCheck := GetTodayText;
  lCurrent := TAppVersion.GetFileVersion;
  FLog.Info(_(rsLogUpdateResult), [ARelease.Version, lCurrent]);
  // Zonder eigen versie (geen versie-info) telt elke geldige release als nieuwer.
  if not TAppVersion.IsNewer(ARelease.Version, lCurrent) then
  begin
    FAvailableRelease := Default(TReleaseInfo);
    SaveSettings;
    if AIsInteractive then
    begin
      Application.MessageBox(PChar(Format(_(rsUpdateUpToDate), [lCurrent])), PChar(_(rsAppName)), MB_OK or MB_ICONINFORMATION);
    end;
    exit;
  end;
  // Blijft in het menu staan zolang de app draait.
  FAvailableRelease := ARelease;
  if AIsInteractive then
  begin
    FSettings.AnnouncedVersion := ARelease.Version;
    SaveSettings;
    if Application.MessageBox(PChar(Format(_(rsUpdateAvailableAsk), [ARelease.Version, lCurrent]) + sLineBreak + sLineBreak
      + _(rsUpdateOpenPage)), PChar(_(rsAppName)),
      MB_YESNO or MB_ICONINFORMATION) = IDYES then
    begin
      OpenReleasePage(ARelease.PageUrl);
    end;
    exit;
  end;
  // Automatisch: elke nieuwe versie maar één keer melden, met een balloon in plaats van een dialoog.
  if SameText(FSettings.AnnouncedVersion, ARelease.Version) then
  begin
    SaveSettings;
    exit;
  end;
  FSettings.AnnouncedVersion := ARelease.Version;
  SaveSettings;
  HandleEngineNotify(Self, TNotifyKind.Info, _(rsUpdateAvailableTitle), Format(_(rsUpdateAvailableBalloon), [ARelease.Version, lCurrent]));
  FIsUpdateBalloon := True;
end;

procedure TTrayForm.OpenReleasePage(const AUrl: string);
begin
  // Altijd een releasepagina van deze repository op github.com (TUpdateCheck.ParseRelease); OpenHttpsUrl
  // weigert bovendien alles wat geen veilige https-URL is.
  TShellHelper.OpenHttpsUrl(AUrl);
end;

procedure TTrayForm.HandleOpenNewVersion(Sender: TObject);
begin
  if FAvailableRelease.PageUrl <> '' then
  begin
    OpenReleasePage(FAvailableRelease.PageUrl);
  end;
end;

procedure TTrayForm.HandleBalloonClick(Sender: TObject);
begin
  if FIsUpdateBalloon and (FAvailableRelease.PageUrl <> '') then
  begin
    OpenReleasePage(FAvailableRelease.PageUrl);
  end;
  FIsUpdateBalloon := False;
end;

procedure TTrayForm.HandleExit(Sender: TObject);
begin
  Close;
end;

procedure TTrayForm.HandleEngineStatus(Sender: TObject);
begin
  UpdateTrayHint;
end;

procedure TTrayForm.HandleEngineNotify(Sender: TObject; const AKind: TNotifyKind; const ATitle, AText: string);
begin
  if not FSettings.BalloonsEnabled then
    exit;
  // Een klik op deze balloon opent niets; alleen de melding van een nieuwe versie zet dit daarna weer aan.
  FIsUpdateBalloon := False;
  FTrayIcon.BalloonTitle := ATitle;
  FTrayIcon.BalloonHint := AText;
  if AKind = TNotifyKind.Warning then
  begin
    FTrayIcon.BalloonFlags := bfWarning;
  end
  else
  begin
    FTrayIcon.BalloonFlags := bfInfo;
  end;
  FTrayIcon.ShowBalloonHint;
end;

procedure TTrayForm.HandleApplicationException(Sender: TObject; E: Exception);
begin
  // Een tray-app zonder venster hoort geen foutdialogen te tonen: alleen loggen.
  if FLog <> nil then
  begin
    FLog.Error(_(rsLogUnhandled), [E.Message, E.ClassName]);
  end;
end;

end.
