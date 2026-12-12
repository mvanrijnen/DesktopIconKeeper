unit IconKeeper.UI.Theme;

{ Thema (overgenomen uit RDCManagerX, RdcmX.UI.Theme): Systeem (volgt Windows: "Kies je standaard-app-modus"),
  Licht (VCL-stijl "Windows11 Modern Light") of Donker ("Windows11 Modern Dark"). De .vsf-bestanden staan in
  styles\ en worden als VCLSTYLE-resources ingebouwd (DesktopIconKeeper.Version.rc).

  De stijl geldt voor het instellingenvenster, het tray-menu en de meldingsvensters (TStyleManager hookt
  menu's en dialogen). TStyleManager.TrySetStyle maakt alle vensters opnieuw aan; het verborgen tray-formulier
  meldt zich daarom in CreateWnd/DestroyWnd opnieuw aan voor sessiemeldingen. Het tray-icoon heeft een eigen
  venster en merkt er niets van. }

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Thema-instelling: System volgt de app-modus van Windows.</summary>
  TUiTheme = (System, Light, Dark);
  {$SCOPEDENUMS OFF}

const
  cUiThemeNames: array[TUiTheme] of string = ('system', 'light', 'dark');

/// <summary>Thema uit de naam in settings.json; onbekend = System.</summary>
function UiThemeFromName(const AName: string): TUiTheme;
/// <summary>Windows-instelling "Kies je standaard-app-modus" = Donker.</summary>
function SystemUsesDarkTheme: Boolean;
/// <summary>Zet de VCL-stijl die bij ATheme hoort. True als de stijl wisselde.</summary>
function ApplyTheme(const ATheme: TUiTheme): Boolean;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Win.Registry,
  Vcl.Styles, // registreert de stijl-engine en laadt de ingebouwde VCLSTYLE-resources
  Vcl.Themes;

const
  scDarkStyle = 'Windows11 Modern Dark';
  scLightStyle = 'Windows11 Modern Light';
  scFallbackStyle = 'Windows';
  scPersonalizeKey = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';
  scAppsUseLightTheme = 'AppsUseLightTheme';

function UiThemeFromName(const AName: string): TUiTheme;
begin
  for Result := Low(TUiTheme) to High(TUiTheme) do
  begin
    if SameText(cUiThemeNames[Result], AName) then
      exit;
  end;
  Result := TUiTheme.System;
end;

function SystemUsesDarkTheme: Boolean;
var
  lRegistry: TRegistry;
begin
  Result := False;
  lRegistry := TRegistry.Create(KEY_READ);
  try
    lRegistry.RootKey := HKEY_CURRENT_USER;
    if lRegistry.OpenKeyReadOnly(scPersonalizeKey) and lRegistry.ValueExists(scAppsUseLightTheme) then
    begin
      Result := lRegistry.ReadInteger(scAppsUseLightTheme) = 0;
    end;
  finally
    FreeAndNil(lRegistry);
  end;
end;

function AvailableStyle(const AName: string): string;
var
  lAvailable: string;
begin
  for lAvailable in TStyleManager.StyleNames do
  begin
    if SameText(lAvailable, AName) then
      exit(lAvailable);
  end;
  Result := scFallbackStyle;
end;

function ApplyTheme(const ATheme: TUiTheme): Boolean;
var
  lIsDark: Boolean;
  lStyleName: string;
begin
  case ATheme of
    TUiTheme.Dark:
      begin
        lIsDark := True;
      end;
    TUiTheme.Light:
      begin
        lIsDark := False;
      end;
  else
    lIsDark := SystemUsesDarkTheme;
  end;
  if lIsDark then
  begin
    lStyleName := AvailableStyle(scDarkStyle);
  end
  else
  begin
    lStyleName := AvailableStyle(scLightStyle);
  end;
  Result := not SameText(TStyleManager.ActiveStyle.Name, lStyleName);
  if Result then
  begin
    Result := TStyleManager.TrySetStyle(lStyleName, False);
  end;
end;

end.
