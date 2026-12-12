unit IconKeeper.Data.Files;

{ Bestandshulpen die alle opslag-units delen: de per-gebruiker datamap en
  atomair wegschrijven (eerst een tijdelijk bestand, daarna één rename). }

interface

type
  /// <summary>Paden en schrijfhulpen voor de bestanden van DesktopIconKeeper.</summary>
  TAppFiles = class
  public
    /// <summary>%APPDATA%\DesktopIconKeeper van de huidige gebruiker; wordt aangemaakt als die nog niet bestaat.</summary>
    class function GetDataFolder: string; static;
    /// <summary>Volledig pad van een bestand in de datamap.</summary>
    class function GetDataFile(const AFileName: string): string; static;
    /// <summary>Leest een UTF-8 tekstbestand (met of zonder BOM).</summary>
    class function ReadText(const AFileName: string): string; static;
    /// <summary>Schrijft tekst als UTF-8 (zonder BOM) naar een tijdelijk bestand en vervangt daarna het doel in één rename.</summary>
    class procedure WriteTextAtomic(const AFileName, AText: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils;

const
  scAppFolderName = 'DesktopIconKeeper';
  scTempSuffix = '.tmp';

class function TAppFiles.GetDataFolder: string;
begin
  // TPath.GetHomePath is op Windows CSIDL_APPDATA, dus per gebruiker (roaming).
  Result := TPath.Combine(TPath.GetHomePath, scAppFolderName);
  ForceDirectories(Result);
end;

class function TAppFiles.GetDataFile(const AFileName: string): string;
begin
  Result := TPath.Combine(GetDataFolder, AFileName);
end;

class function TAppFiles.ReadText(const AFileName: string): string;
begin
  Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
end;

class procedure TAppFiles.WriteTextAtomic(const AFileName, AText: string);
var
  lTempFile: string;
begin
  lTempFile := AFileName + scTempSuffix;
  TFile.WriteAllBytes(lTempFile, TEncoding.UTF8.GetBytes(AText));
  // MoveFileEx met REPLACE_EXISTING is een atomaire vervanging op hetzelfde volume:
  // een lezer ziet altijd óf het oude óf het nieuwe bestand, nooit een half bestand.
  if not MoveFileEx(PChar(lTempFile), PChar(AFileName), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    RaiseLastOSError;
end;

end.
