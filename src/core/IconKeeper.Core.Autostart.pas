unit IconKeeper.Core.Autostart;

{ Starten met Windows via HKCU\Software\Microsoft\Windows\CurrentVersion\Run. }

interface

type
  /// <summary>Beheert de Run-waarde van de huidige gebruiker.</summary>
  TAutostart = class
  public
    /// <summary>True als de Run-waarde bestaat en naar deze exe wijst.</summary>
    class function IsEnabled: Boolean; static;
    /// <summary>Zet de Run-waarde (naar deze exe) of verwijdert hem.</summary>
    class procedure SetEnabled(const AValue: Boolean); static;
  end;

implementation

uses
  IconKeeper.Core.Lang,
  Winapi.Windows,
  System.SysUtils,
  System.Win.Registry;

const
  scRunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  scValueName = 'DesktopIconKeeper';
  scQuote = '"';

resourcestring
  rsRunKeyOpenFailed = 'Kan registersleutel HKCU\%s niet openen.';

function BuildCommand: string;
begin
  Result := scQuote + ParamStr(0) + scQuote;
end;

class function TAutostart.IsEnabled: Boolean;
var
  lRegistry: TRegistry;
begin
  Result := False;
  lRegistry := nil;
  try
    lRegistry := TRegistry.Create(KEY_READ);
    lRegistry.RootKey := HKEY_CURRENT_USER;
    if lRegistry.OpenKeyReadOnly(scRunKey) and lRegistry.ValueExists(scValueName) then
    begin
      Result := SameText(lRegistry.ReadString(scValueName), BuildCommand);
    end;
  finally
    FreeAndNil(lRegistry);
  end;
end;

class procedure TAutostart.SetEnabled(const AValue: Boolean);
var
  lRegistry: TRegistry;
begin
  lRegistry := nil;
  try
    lRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
    lRegistry.RootKey := HKEY_CURRENT_USER;
    if not lRegistry.OpenKey(scRunKey, True) then
      raise ERegistryException.CreateFmt(_(rsRunKeyOpenFailed), [scRunKey]);
    if AValue then
    begin
      lRegistry.WriteString(scValueName, BuildCommand);
    end
    else
    begin
      if lRegistry.ValueExists(scValueName) then
      begin
        lRegistry.DeleteValue(scValueName);
      end;
    end;
  finally
    FreeAndNil(lRegistry);
  end;
end;

end.
