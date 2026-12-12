unit IconKeeper.Core.Log;

{ Eenvoudig tekstlog. Bij ongeveer 1 MB wordt het huidige bestand hernoemd naar
  <naam>.1.log (de vorige backup vervalt) en begint een nieuw bestand. }

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Ernst van een logregel.</summary>
  TLogLevel = (Info, Warning, Error);
  {$SCOPEDENUMS OFF}

  /// <summary>Tekstlog met rotatie. Logfouten worden genegeerd: loggen mag de app nooit laten falen.</summary>
  TLogger = class
  private
    FFileName: string;
    FEnabled: Boolean;
    procedure RotateIfNeeded;
    procedure AppendLine(const ALine: string);
  public
    /// <summary>Maakt een logger die naar AFileName schrijft.</summary>
    constructor Create(const AFileName: string);
    /// <summary>Schrijft een regel met tijdstempel en niveau.</summary>
    procedure Log(const ALevel: TLogLevel; const AText: string);
    /// <summary>Informatieve regel.</summary>
    procedure Info(const AText: string); overload;
    /// <summary>Informatieve regel met Format-argumenten.</summary>
    procedure Info(const AFormat: string; const AArgs: array of const); overload;
    /// <summary>Waarschuwing.</summary>
    procedure Warning(const AText: string); overload;
    /// <summary>Waarschuwing met Format-argumenten.</summary>
    procedure Warning(const AFormat: string; const AArgs: array of const); overload;
    /// <summary>Foutmelding.</summary>
    procedure Error(const AText: string); overload;
    /// <summary>Foutmelding met Format-argumenten.</summary>
    procedure Error(const AFormat: string; const AArgs: array of const); overload;
    /// <summary>Volledig pad van het logbestand.</summary>
    property FileName: string read FFileName;
    /// <summary>Uitgeschakeld = er wordt niets weggeschreven.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils;

const
  cMaxLogSize = 1024 * 1024;
  scBackupExtension = '.1.log';
  scTimestampFormat = 'yyyy-mm-dd hh:nn:ss.zzz';
  scLevelNames: array[TLogLevel] of string = ('INFO ', 'WARN ', 'ERROR');

constructor TLogger.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FEnabled := True;
end;

procedure TLogger.RotateIfNeeded;
var
  lData: TWin32FileAttributeData;
  lSize: Int64;
  lBackup: string;
begin
  if not GetFileAttributesEx(PChar(FFileName), GetFileExInfoStandard, @lData) then
    exit;
  lSize := (Int64(lData.nFileSizeHigh) shl 32) or lData.nFileSizeLow;
  if lSize < cMaxLogSize then
    exit;
  lBackup := ChangeFileExt(FFileName, scBackupExtension);
  System.SysUtils.DeleteFile(lBackup);
  RenameFile(FFileName, lBackup);
end;

procedure TLogger.AppendLine(const ALine: string);
var
  lStream: TFileStream;
  lBytes: TBytes;
begin
  lBytes := TEncoding.UTF8.GetBytes(ALine + sLineBreak);
  lStream := nil;
  try
    if FileExists(FFileName) then
    begin
      lStream := TFileStream.Create(FFileName, fmOpenWrite or fmShareDenyWrite);
    end
    else
    begin
      lStream := TFileStream.Create(FFileName, fmCreate or fmShareDenyWrite);
    end;
    lStream.Seek(0, soEnd);
    lStream.WriteBuffer(lBytes, Length(lBytes));
  finally
    FreeAndNil(lStream);
  end;
end;

procedure TLogger.Log(const ALevel: TLogLevel; const AText: string);
begin
  if not FEnabled then
    exit;
  try
    RotateIfNeeded;
    AppendLine(Format('%s [%s] %s', [FormatDateTime(scTimestampFormat, Now), scLevelNames[ALevel], AText]));
  except
    on E: Exception do
    begin
      // Bewust genegeerd: een vol of vergrendeld logbestand mag de detectie niet stoppen.
    end;
  end;
end;

procedure TLogger.Info(const AText: string);
begin
  Log(TLogLevel.Info, AText);
end;

procedure TLogger.Info(const AFormat: string; const AArgs: array of const);
begin
  Log(TLogLevel.Info, Format(AFormat, AArgs));
end;

procedure TLogger.Warning(const AText: string);
begin
  Log(TLogLevel.Warning, AText);
end;

procedure TLogger.Warning(const AFormat: string; const AArgs: array of const);
begin
  Log(TLogLevel.Warning, Format(AFormat, AArgs));
end;

procedure TLogger.Error(const AText: string);
begin
  Log(TLogLevel.Error, AText);
end;

procedure TLogger.Error(const AFormat: string; const AArgs: array of const);
begin
  Log(TLogLevel.Error, Format(AFormat, AArgs));
end;

end.
