unit IconKeeper.Data.Settings;

{ Instellingen in %APPDATA%\DesktopIconKeeper\settings.json. Ontbrekende of
  ongeldige waarden vallen terug op de standaard en worden binnen de grenzen gezet. }

interface

uses
  System.SysUtils;

type
  /// <summary>Het instellingenbestand is onleesbaar.</summary>
  EAppSettings = class(Exception);

  /// <summary>Alle instelbare waarden van de app.</summary>
  TAppSettings = class
  public
    const
      cDefaultDetectionIntervalMs = 2000;
      cMinDetectionIntervalMs = 500;
      cMaxDetectionIntervalMs = 60000;
      cDefaultSettleDelayMs = 2000;
      cMinSettleDelayMs = 250;
      cMaxSettleDelayMs = 60000;
      cDefaultVerifyDelayMs = 1500;
      cMinVerifyDelayMs = 250;
      cMaxVerifyDelayMs = 60000;
      cDefaultMaxRestoreAttempts = 2;
      /// <summary>Standaardmarge: een scherm dat hooguit zoveel pixels verschoven is, geldt als dezelfde opstelling.</summary>
      cDefaultShiftMarginPx = 200;
      cMinShiftMarginPx = 0;
      cMaxShiftMarginPx = 5000;
      cMinRestoreAttempts = 1;
      cMaxRestoreAttempts = 10;
  private
    FFileName: string;
    FDetectionIntervalMs: Integer;
    FSettleDelayMs: Integer;
    FVerifyDelayMs: Integer;
    FMaxRestoreAttempts: Integer;
    FShiftMarginPx: Integer;
    FScaledRestore: Boolean;
    FLanguage: string;
    FTheme: string;
    FBalloonsEnabled: Boolean;
    FLoggingEnabled: Boolean;
    FPaused: Boolean;
    FCheckForUpdates: Boolean;
    FLastUpdateCheck: string;
    FAnnouncedVersion: string;
    procedure ApplyDefaults;
    procedure Normalize;
  public
    /// <summary>Maakt instellingen met standaardwaarden voor bestand AFileName.</summary>
    constructor Create(const AFileName: string);
    /// <summary>Leest het bestand; bestaat het niet, dan blijven de standaardwaarden staan.</summary>
    procedure Load;
    /// <summary>Schrijft het bestand atomair weg.</summary>
    procedure Save;
    /// <summary>Volledig pad van settings.json.</summary>
    property FileName: string read FFileName;
    /// <summary>Interval van de detectietimer in ms (minimaal 500).</summary>
    property DetectionIntervalMs: Integer read FDetectionIntervalMs write FDetectionIntervalMs;
    /// <summary>Rustperiode na een configuratiewissel of herstel in ms.</summary>
    property SettleDelayMs: Integer read FSettleDelayMs write FSettleDelayMs;
    /// <summary>Wachttijd tussen een herstel en de controle daarvan in ms.</summary>
    property VerifyDelayMs: Integer read FVerifyDelayMs write FVerifyDelayMs;
    /// <summary>Maximaal aantal herstelpogingen per wissel.</summary>
    property MaxRestoreAttempts: Integer read FMaxRestoreAttempts write FMaxRestoreAttempts;
    /// <summary>Marge in pixels waarbinnen een verschoven scherm als dezelfde opstelling geldt (0 = alleen exact).</summary>
    property ShiftMarginPx: Integer read FShiftMarginPx write FShiftMarginPx;
    /// <summary>Bij een opstelling zonder eigen indeling die van de meest vergelijkbare opstelling omrekenen.</summary>
    property ScaledRestore: Boolean read FScaledRestore write FScaledRestore;
    /// <summary>Taal van de UI: 'system', 'nl' of 'en' (mvr.Core.Lang).</summary>
    property Language: string read FLanguage write FLanguage;
    /// <summary>Thema: 'system', 'light' of 'dark' (mvr.UI.Theme).</summary>
    property Theme: string read FTheme write FTheme;
    /// <summary>Balloon-meldingen tonen.</summary>
    property BalloonsEnabled: Boolean read FBalloonsEnabled write FBalloonsEnabled;
    /// <summary>Logbestand bijhouden.</summary>
    property LoggingEnabled: Boolean read FLoggingEnabled write FLoggingEnabled;
    /// <summary>Automatische detectie gepauzeerd (blijft bewaard over herstarts heen).</summary>
    property Paused: Boolean read FPaused write FPaused;
    /// <summary>Eén keer per dag bij GitHub controleren op een nieuwe versie (mvr.Win.UpdateCheck).</summary>
    property CheckForUpdates: Boolean read FCheckForUpdates write FCheckForUpdates;
    /// <summary>Lokale datum (yyyy-mm-dd) van de laatste geslaagde versiecontrole; leeg = nog nooit.</summary>
    property LastUpdateCheck: string read FLastUpdateCheck write FLastUpdateCheck;
    /// <summary>De laatste nieuwe versie die gemeld is; elke versie wordt automatisch maar één keer gemeld.</summary>
    property AnnouncedVersion: string read FAnnouncedVersion write FAnnouncedVersion;
  end;

implementation

uses
  System.JSON,
  System.Math,
  mvr.Core.Files,
  mvr.Core.Lang;

const
  cJsonIndent = 2;
  scJsonDetectionInterval = 'detectionIntervalMs';
  scJsonSettleDelay = 'settleDelayMs';
  scJsonVerifyDelay = 'verifyDelayMs';
  scJsonMaxRestoreAttempts = 'maxRestoreAttempts';
  scJsonShiftMargin = 'shiftMarginPx';
  scJsonScaledRestore = 'scaledRestore';
  scJsonLanguage = 'language';
  scJsonTheme = 'theme';
  scSystem = 'system';
  scJsonBalloons = 'balloonsEnabled';
  scJsonLogging = 'loggingEnabled';
  scJsonPaused = 'paused';
  scJsonCheckForUpdates = 'checkForUpdates';
  scJsonLastUpdateCheck = 'lastUpdateCheck';
  scJsonAnnouncedVersion = 'announcedVersion';

resourcestring
  rsInvalidSettings = 'Instellingenbestand %s is geen geldig JSON-object.';

constructor TAppSettings.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  ApplyDefaults;
end;

procedure TAppSettings.ApplyDefaults;
begin
  FDetectionIntervalMs := cDefaultDetectionIntervalMs;
  FSettleDelayMs := cDefaultSettleDelayMs;
  FVerifyDelayMs := cDefaultVerifyDelayMs;
  FMaxRestoreAttempts := cDefaultMaxRestoreAttempts;
  FShiftMarginPx := cDefaultShiftMarginPx;
  FScaledRestore := True;
  FLanguage := scSystem;
  FTheme := scSystem;
  FBalloonsEnabled := True;
  FLoggingEnabled := True;
  FPaused := False;
  FCheckForUpdates := True;
  FLastUpdateCheck := '';
  FAnnouncedVersion := '';
end;

procedure TAppSettings.Normalize;
begin
  FDetectionIntervalMs := EnsureRange(FDetectionIntervalMs, cMinDetectionIntervalMs, cMaxDetectionIntervalMs);
  FSettleDelayMs := EnsureRange(FSettleDelayMs, cMinSettleDelayMs, cMaxSettleDelayMs);
  FVerifyDelayMs := EnsureRange(FVerifyDelayMs, cMinVerifyDelayMs, cMaxVerifyDelayMs);
  FMaxRestoreAttempts := EnsureRange(FMaxRestoreAttempts, cMinRestoreAttempts, cMaxRestoreAttempts);
  FShiftMarginPx := EnsureRange(FShiftMarginPx, cMinShiftMarginPx, cMaxShiftMarginPx);
end;

procedure TAppSettings.Load;
var
  lValue: TJSONValue;
  lRoot: TJSONObject;
begin
  ApplyDefaults;
  // Een save die tussen schrijven en hernoemen werd onderbroken: neem het .tmp-bestand over.
  TAtomicFile.RecoverInterruptedSave(FFileName);
  if not FileExists(FFileName) then
    exit;
  lValue := nil;
  try
    lValue := TJSONObject.ParseJSONValue(TAtomicFile.ReadText(FFileName));
    if not (lValue is TJSONObject) then
      raise EAppSettings.CreateFmt(_(rsInvalidSettings), [FFileName]);
    lRoot := TJSONObject(lValue);
    lRoot.TryGetValue<Integer>(scJsonDetectionInterval, FDetectionIntervalMs);
    lRoot.TryGetValue<Integer>(scJsonSettleDelay, FSettleDelayMs);
    lRoot.TryGetValue<Integer>(scJsonVerifyDelay, FVerifyDelayMs);
    lRoot.TryGetValue<Integer>(scJsonMaxRestoreAttempts, FMaxRestoreAttempts);
    lRoot.TryGetValue<Integer>(scJsonShiftMargin, FShiftMarginPx);
    lRoot.TryGetValue<Boolean>(scJsonScaledRestore, FScaledRestore);
    lRoot.TryGetValue<string>(scJsonLanguage, FLanguage);
    lRoot.TryGetValue<string>(scJsonTheme, FTheme);
    lRoot.TryGetValue<Boolean>(scJsonBalloons, FBalloonsEnabled);
    lRoot.TryGetValue<Boolean>(scJsonLogging, FLoggingEnabled);
    lRoot.TryGetValue<Boolean>(scJsonPaused, FPaused);
    lRoot.TryGetValue<Boolean>(scJsonCheckForUpdates, FCheckForUpdates);
    lRoot.TryGetValue<string>(scJsonLastUpdateCheck, FLastUpdateCheck);
    lRoot.TryGetValue<string>(scJsonAnnouncedVersion, FAnnouncedVersion);
  finally
    FreeAndNil(lValue);
  end;
  Normalize;
end;

procedure TAppSettings.Save;
var
  lRoot: TJSONObject;
begin
  Normalize;
  lRoot := nil;
  try
    lRoot := TJSONObject.Create;
    lRoot.AddPair(scJsonDetectionInterval, TJSONNumber.Create(FDetectionIntervalMs));
    lRoot.AddPair(scJsonSettleDelay, TJSONNumber.Create(FSettleDelayMs));
    lRoot.AddPair(scJsonVerifyDelay, TJSONNumber.Create(FVerifyDelayMs));
    lRoot.AddPair(scJsonMaxRestoreAttempts, TJSONNumber.Create(FMaxRestoreAttempts));
    lRoot.AddPair(scJsonShiftMargin, TJSONNumber.Create(FShiftMarginPx));
    lRoot.AddPair(scJsonScaledRestore, TJSONBool.Create(FScaledRestore));
    lRoot.AddPair(scJsonLanguage, FLanguage);
    lRoot.AddPair(scJsonTheme, FTheme);
    lRoot.AddPair(scJsonBalloons, TJSONBool.Create(FBalloonsEnabled));
    lRoot.AddPair(scJsonLogging, TJSONBool.Create(FLoggingEnabled));
    lRoot.AddPair(scJsonPaused, TJSONBool.Create(FPaused));
    lRoot.AddPair(scJsonCheckForUpdates, TJSONBool.Create(FCheckForUpdates));
    lRoot.AddPair(scJsonLastUpdateCheck, FLastUpdateCheck);
    lRoot.AddPair(scJsonAnnouncedVersion, FAnnouncedVersion);
    TAtomicFile.WriteText(FFileName, lRoot.Format(cJsonIndent));
  finally
    FreeAndNil(lRoot);
  end;
end;

end.
