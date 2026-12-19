unit IconKeeper.UI.SettingsForm;

{ Klein instellingenvenster, volledig in code opgebouwd (geen .dfm), zodat het
  project zonder IDE bouwt. Opgebouwd in 96-dpi-maten en daarna geschaald naar
  de DPI van de monitor waar de muis staat. }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  IconKeeper.Data.Settings;

type
  /// <summary>Dialoog voor de instellingen van DesktopIconKeeper.</summary>
  TSettingsForm = class(TForm)
  private
    FDetectionEdit: TEdit;
    FSettleEdit: TEdit;
    FVerifyEdit: TEdit;
    FAttemptsEdit: TEdit;
    FShiftMarginEdit: TEdit;
    FBalloonsCheck: TCheckBox;
    FLoggingCheck: TCheckBox;
    FUpdateCheck: TCheckBox;
    FScaledRestoreCheck: TCheckBox;
    FLanguageCombo: TComboBox;
    FThemeCombo: TComboBox;
    procedure BuildControls;
    function AddComboRow(const ATop: Integer; const ACaption: string; const AItems: array of string): TComboBox;
    function AddNumberRow(const ATop: Integer; const ACaption: string): TEdit;
    function AddCheckBox(const ATop: Integer; const ACaption: string): TCheckBox;
    function AddButton(const ALeft, ATop: Integer; const ACaption: string): TButton;
    procedure FitClientToControls(const AMargin: Integer);
    procedure PlaceOnCursorMonitor;
    procedure LoadFrom(const ASettings: TAppSettings);
    procedure StoreTo(const ASettings: TAppSettings);
    function IsValueValid(const AEdit: TEdit; const AMin, AMax: Integer; const AName: string): Boolean;
    function IsInputValid: Boolean;
    procedure HandleOk(Sender: TObject);
  public
    /// <summary>Maakt het formulier zonder .dfm.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Toont de dialoog; True als de gebruiker op OK drukte (ASettings is dan bijgewerkt, nog niet opgeslagen).</summary>
    class function Execute(const ASettings: TAppSettings): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.UITypes,
  Vcl.Dialogs,
  mvr.Core.Lang,
  mvr.UI.Theme;

const
  cDesignPpi = 96;
  cMargin = 16;
  cRowHeight = 32;
  cLabelWidth = 250;
  cEditLeft = cMargin + cLabelWidth + 8;
  cEditWidth = 110;
  cClientWidth = cEditLeft + cEditWidth + cMargin;
  cButtonWidth = 90;
  cButtonHeight = 28;
  cFontHeight = -12;
  cLabelHeight = 20;
  cLabelOffset = 3;
  cEditHeight = 23;
  cCheckBoxHeight = 20;
  scFontName = 'Segoe UI';
  // Taalnamen staan altijd in hun eigen taal.
  scDutchName = 'Nederlands';
  scEnglishName = 'English';

resourcestring
  rsCaption = 'DesktopIconKeeper - Instellingen';
  rsDetectionInterval = 'Detectie-interval (ms)';
  rsSettleDelay = 'Rustperiode na wissel (ms)';
  rsVerifyDelay = 'Controle-wachttijd na herstel (ms)';
  rsMaxAttempts = 'Maximaal aantal herstelpogingen';
  rsShiftMargin = 'Marge verschoven scherm (px)';
  rsScaledRestore = 'Nieuwe opstelling: vergelijkbare indeling omrekenen';
  rsBalloons = 'Balloon-meldingen tonen';
  rsLogging = 'Logbestand bijhouden';
  rsCheckForUpdates = 'Dagelijks controleren op een nieuwe versie';
  rsLanguage = 'Taal';
  rsTheme = 'Thema';
  rsSystem = 'Systeem';
  rsLight = 'Licht';
  rsDark = 'Donker';
  rsOk = 'OK';
  rsCancel = 'Annuleren';
  rsInvalidValue = '%s moet een geheel getal tussen %d en %d zijn.';

constructor TSettingsForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  BuildControls;
end;

function TSettingsForm.AddNumberRow(const ATop: Integer; const ACaption: string): TEdit;
var
  lLabel: TLabel;
begin
  lLabel := TLabel.Create(Self);
  lLabel.Parent := Self;
  lLabel.SetBounds(cMargin, ATop + cLabelOffset, cLabelWidth, cLabelHeight);
  lLabel.Caption := ACaption;
  Result := TEdit.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(cEditLeft, ATop, cEditWidth, cEditHeight);
  Result.NumbersOnly := True;
  Result.Alignment := taRightJustify;
end;

function TSettingsForm.AddComboRow(const ATop: Integer; const ACaption: string; const AItems: array of string): TComboBox;
var
  lLabel: TLabel;
  lItem: string;
begin
  lLabel := TLabel.Create(Self);
  lLabel.Parent := Self;
  lLabel.SetBounds(cMargin, ATop + cLabelOffset, cLabelWidth, cLabelHeight);
  lLabel.Caption := ACaption;
  Result := TComboBox.Create(Self);
  Result.Parent := Self;
  Result.Style := csDropDownList;
  Result.SetBounds(cEditLeft, ATop, cEditWidth, cEditHeight);
  for lItem in AItems do
  begin
    Result.Items.Add(lItem);
  end;
end;

function TSettingsForm.AddCheckBox(const ATop: Integer; const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(cMargin, ATop, cClientWidth - 2 * cMargin, cCheckBoxHeight);
  Result.Caption := ACaption;
end;

function TSettingsForm.AddButton(const ALeft, ATop: Integer; const ACaption: string): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(ALeft, ATop, cButtonWidth, cButtonHeight);
  Result.Caption := ACaption;
end;

procedure TSettingsForm.BuildControls;
var
  lTop: Integer;
  lOkButton: TButton;
  lCancelButton: TButton;
begin
  Caption := _(rsCaption);
  BorderStyle := bsDialog;
  Position := poDesigned;
  Font.Name := scFontName;
  Font.Height := cFontHeight;

  lTop := cMargin;
  FDetectionEdit := AddNumberRow(lTop, _(rsDetectionInterval));
  Inc(lTop, cRowHeight);
  FSettleEdit := AddNumberRow(lTop, _(rsSettleDelay));
  Inc(lTop, cRowHeight);
  FVerifyEdit := AddNumberRow(lTop, _(rsVerifyDelay));
  Inc(lTop, cRowHeight);
  FAttemptsEdit := AddNumberRow(lTop, _(rsMaxAttempts));
  Inc(lTop, cRowHeight);
  FShiftMarginEdit := AddNumberRow(lTop, _(rsShiftMargin));
  Inc(lTop, cRowHeight);
  // Volgorde = TUiLanguage en TUiTheme.
  FLanguageCombo := AddComboRow(lTop, _(rsLanguage), [_(rsSystem), scDutchName, scEnglishName]);
  Inc(lTop, cRowHeight);
  FThemeCombo := AddComboRow(lTop, _(rsTheme), [_(rsSystem), _(rsLight), _(rsDark)]);
  Inc(lTop, cRowHeight + 4);
  FScaledRestoreCheck := AddCheckBox(lTop, _(rsScaledRestore));
  Inc(lTop, cRowHeight - 6);
  FBalloonsCheck := AddCheckBox(lTop, _(rsBalloons));
  Inc(lTop, cRowHeight - 6);
  FLoggingCheck := AddCheckBox(lTop, _(rsLogging));
  Inc(lTop, cRowHeight - 6);
  FUpdateCheck := AddCheckBox(lTop, _(rsCheckForUpdates));
  Inc(lTop, cRowHeight + 8);

  lOkButton := AddButton(cClientWidth - cMargin - 2 * cButtonWidth - 8, lTop, _(rsOk));
  lOkButton.Default := True;
  lOkButton.OnClick := HandleOk;
  lCancelButton := AddButton(cClientWidth - cMargin - cButtonWidth, lTop, _(rsCancel));
  lCancelButton.Cancel := True;
  lCancelButton.ModalResult := mrCancel;

  ClientWidth := cClientWidth;
  ClientHeight := lTop + cButtonHeight + cMargin;
end;

procedure TSettingsForm.FitClientToControls(const AMargin: Integer);
var
  lIndex: Integer;
  lRight: Integer;
  lBottom: Integer;
begin
  lRight := 0;
  lBottom := 0;
  for lIndex := 0 to ControlCount - 1 do
  begin
    if Controls[lIndex].BoundsRect.Right > lRight then
    begin
      lRight := Controls[lIndex].BoundsRect.Right;
    end;
    if Controls[lIndex].BoundsRect.Bottom > lBottom then
    begin
      lBottom := Controls[lIndex].BoundsRect.Bottom;
    end;
  end;
  ClientWidth := lRight + AMargin;
  ClientHeight := lBottom + AMargin;
end;

procedure TSettingsForm.PlaceOnCursorMonitor;
var
  lMonitor: TMonitor;
  lArea: TRect;
begin
  lMonitor := Screen.MonitorFromPoint(Mouse.CursorPos);
  if lMonitor = nil then
  begin
    lMonitor := Screen.PrimaryMonitor;
  end;
  // Alles is in 96-dpi-maten neergezet; nu één keer naar de doel-DPI schalen.
  if lMonitor.PixelsPerInch <> cDesignPpi then
  begin
    ScaleForPPI(lMonitor.PixelsPerInch);
  end;
  // ScaleForPPI schaalt de controls, maar niet betrouwbaar de clientgrootte van een
  // CreateNew-formulier: dan vallen de invoervakken en knoppen buiten het venster.
  // Daarom de clientgrootte afleiden uit de geschaalde controls.
  FitClientToControls(MulDiv(cMargin, lMonitor.PixelsPerInch, cDesignPpi));
  lArea := lMonitor.WorkareaRect;
  Left := lArea.Left + (lArea.Width - Width) div 2;
  Top := lArea.Top + (lArea.Height - Height) div 2;
end;

procedure TSettingsForm.LoadFrom(const ASettings: TAppSettings);
begin
  FDetectionEdit.Text := IntToStr(ASettings.DetectionIntervalMs);
  FSettleEdit.Text := IntToStr(ASettings.SettleDelayMs);
  FVerifyEdit.Text := IntToStr(ASettings.VerifyDelayMs);
  FAttemptsEdit.Text := IntToStr(ASettings.MaxRestoreAttempts);
  FShiftMarginEdit.Text := IntToStr(ASettings.ShiftMarginPx);
  FLanguageCombo.ItemIndex := Ord(UiLanguageFromName(ASettings.Language));
  FThemeCombo.ItemIndex := Ord(UiThemeFromName(ASettings.Theme));
  FBalloonsCheck.Checked := ASettings.BalloonsEnabled;
  FLoggingCheck.Checked := ASettings.LoggingEnabled;
  FUpdateCheck.Checked := ASettings.CheckForUpdates;
  FScaledRestoreCheck.Checked := ASettings.ScaledRestore;
end;

procedure TSettingsForm.StoreTo(const ASettings: TAppSettings);
begin
  ASettings.DetectionIntervalMs := StrToInt(FDetectionEdit.Text);
  ASettings.SettleDelayMs := StrToInt(FSettleEdit.Text);
  ASettings.VerifyDelayMs := StrToInt(FVerifyEdit.Text);
  ASettings.MaxRestoreAttempts := StrToInt(FAttemptsEdit.Text);
  ASettings.ShiftMarginPx := StrToInt(FShiftMarginEdit.Text);
  ASettings.Language := cUiLanguageNames[TUiLanguage(FLanguageCombo.ItemIndex)];
  ASettings.Theme := cUiThemeNames[TUiTheme(FThemeCombo.ItemIndex)];
  ASettings.BalloonsEnabled := FBalloonsCheck.Checked;
  ASettings.LoggingEnabled := FLoggingCheck.Checked;
  ASettings.CheckForUpdates := FUpdateCheck.Checked;
  ASettings.ScaledRestore := FScaledRestoreCheck.Checked;
end;

function TSettingsForm.IsValueValid(const AEdit: TEdit; const AMin, AMax: Integer; const AName: string): Boolean;
var
  lValue: Integer;
begin
  Result := TryStrToInt(AEdit.Text, lValue) and (lValue >= AMin) and (lValue <= AMax);
  if not Result then
  begin
    MessageDlg(Format(_(rsInvalidValue), [AName, AMin, AMax]), TMsgDlgType.mtWarning, [TMsgDlgBtn.mbOK], 0);
    AEdit.SetFocus;
  end;
end;

function TSettingsForm.IsInputValid: Boolean;
begin
  Result := IsValueValid(FDetectionEdit, TAppSettings.cMinDetectionIntervalMs, TAppSettings.cMaxDetectionIntervalMs, _(rsDetectionInterval))
    and IsValueValid(FSettleEdit, TAppSettings.cMinSettleDelayMs, TAppSettings.cMaxSettleDelayMs, _(rsSettleDelay))
    and IsValueValid(FVerifyEdit, TAppSettings.cMinVerifyDelayMs, TAppSettings.cMaxVerifyDelayMs, _(rsVerifyDelay))
    and IsValueValid(FAttemptsEdit, TAppSettings.cMinRestoreAttempts, TAppSettings.cMaxRestoreAttempts, _(rsMaxAttempts))
    and IsValueValid(FShiftMarginEdit, TAppSettings.cMinShiftMarginPx, TAppSettings.cMaxShiftMarginPx, _(rsShiftMargin));
end;

procedure TSettingsForm.HandleOk(Sender: TObject);
begin
  if IsInputValid then
  begin
    ModalResult := mrOk;
  end;
end;

class function TSettingsForm.Execute(const ASettings: TAppSettings): Boolean;
var
  lForm: TSettingsForm;
begin
  lForm := nil;
  try
    lForm := TSettingsForm.Create(nil);
    lForm.LoadFrom(ASettings);
    lForm.PlaceOnCursorMonitor;
    Result := lForm.ShowModal = mrOk;
    if Result then
    begin
      lForm.StoreTo(ASettings);
    end;
  finally
    FreeAndNil(lForm);
  end;
end;

end.
