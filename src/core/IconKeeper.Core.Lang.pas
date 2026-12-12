unit IconKeeper.Core.Lang;

(* Taal van de gebruikersinterface: Nederlands of Engels (overgenomen uit RDCManagerX, RdcmX.Lang).

  De bronteksten in de code zijn Nederlands (resourcestrings). Engels komt uit een gettext-catalogus,
  lang\en.po, ingebouwd als RCDATA LANG_EN (DesktopIconKeeper.Version.rc). Bijhouden met tools\i18n.py:
    python tools\i18n.py update   (voegt nieuwe teksten toe, haalt verdwenen teksten weg)
    python tools\i18n.py check    (faalt als een tekst geen Engelse vertaling heeft)

  - _(rsTekst) geeft de tekst in de actieve taal. Gebruik het bij elk gebruik van een resourcestring, ook
    bij formaatstrings: Format(_(rsTekst), [...]).
  - De taal wordt gekozen bij het starten (instelling Language) en kan tijdens het draaien wisselen
    (SetUiLanguage): het tray-menu wordt bij elke popup opnieuw opgebouwd en het instellingenvenster bij
    elke keer openen. Alles draait op de hoofdthread.
  - Zonder catalogus (Nederlands) geeft _ de brontekst ongewijzigd terug. *)

interface

uses
  System.Generics.Collections;

type
  {$SCOPEDENUMS ON}
  /// <summary>Taalinstelling: System volgt de weergavetaal van Windows.</summary>
  TUiLanguage = (System, Dutch, English);
  {$SCOPEDENUMS OFF}

const
  cUiLanguageNames: array[TUiLanguage] of string = ('system', 'nl', 'en');

/// <summary>Taal uit de naam in settings.json; onbekend = System.</summary>
function UiLanguageFromName(const AName: string): TUiLanguage;
/// <summary>'nl' als de weergavetaal van Windows Nederlands is, anders 'en'.</summary>
function SystemLanguageCode: string;
/// <summary>'en' of 'nl' voor een taalinstelling (System volgt Windows).</summary>
function ResolveLanguageCode(const ALanguage: TUiLanguage): string;
/// <summary>Activeert een taal ('en' of 'nl'). 'en' laadt de ingebouwde catalogus; zonder catalogus blijft het Nederlands.</summary>
procedure SetUiLanguage(const ACode: string);
/// <summary>De actieve taal: 'en' of 'nl'.</summary>
function UiLanguageCode: string;
/// <summary>De tekst in de actieve taal; de Nederlandse brontekst als er geen vertaling is.</summary>
function _(const AText: string): string;
/// <summary>Leest een .po-catalogus (msgid/msgstr met vervolgregels) in ACatalogue. Lege msgstr en de kop worden overgeslagen.</summary>
procedure ParsePoCatalogue(const AText: string; const ACatalogue: TDictionary<string, string>);

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils;

const
  scDutch = 'nl';
  scEnglish = 'en';
  scEnglishResource = 'LANG_EN';

var
  GCatalogue: TDictionary<string, string>;
  GLanguageCode: string = scDutch;

function UiLanguageFromName(const AName: string): TUiLanguage;
begin
  for Result := Low(TUiLanguage) to High(TUiLanguage) do
  begin
    if SameText(cUiLanguageNames[Result], AName) then
      exit;
  end;
  Result := TUiLanguage.System;
end;

function SystemLanguageCode: string;
begin
  if (GetUserDefaultUILanguage and $3FF) = LANG_DUTCH then
  begin
    Result := scDutch;
  end
  else
  begin
    Result := scEnglish;
  end;
end;

function ResolveLanguageCode(const ALanguage: TUiLanguage): string;
begin
  case ALanguage of
    TUiLanguage.English:
      begin
        Result := scEnglish;
      end;
    TUiLanguage.Dutch:
      begin
        Result := scDutch;
      end;
  else
    Result := SystemLanguageCode;
  end;
end;

function UnescapePo(const AText: string): string;
var
  lBuilder: TStringBuilder;
  lIndex: Integer;
begin
  lBuilder := TStringBuilder.Create(Length(AText));
  try
    lIndex := 1;
    while lIndex <= Length(AText) do
    begin
      if (AText[lIndex] = '\') and (lIndex < Length(AText)) then
      begin
        Inc(lIndex);
        case AText[lIndex] of
          'n': lBuilder.Append(#10);
          'r': lBuilder.Append(#13);
          't': lBuilder.Append(#9);
        else
          lBuilder.Append(AText[lIndex]); // \" en \\
        end;
      end
      else
      begin
        lBuilder.Append(AText[lIndex]);
      end;
      Inc(lIndex);
    end;
    Result := lBuilder.ToString;
  finally
    FreeAndNil(lBuilder);
  end;
end;

{ De inhoud van een PO-string tussen aanhalingstekens ("..."), ontsnapt; '' als de regel er geen is. }
function QuotedPoValue(const ALine: string): string;
var
  lLine: string;
begin
  lLine := Trim(ALine);
  if (Length(lLine) >= 2) and (lLine[1] = '"') and (lLine[Length(lLine)] = '"') then
  begin
    Result := UnescapePo(Copy(lLine, 2, Length(lLine) - 2));
  end
  else
  begin
    Result := '';
  end;
end;

procedure ParsePoCatalogue(const AText: string; const ACatalogue: TDictionary<string, string>);
type
  TPart = (ppNone, ppId, ppStr);
var
  lId: string;
  lLine: string;
  lLines: TStringList;
  lPart: TPart;
  lStr: string;

  procedure Flush;
  begin
    if (lPart <> ppNone) and (lId <> '') and (lStr <> '') then
    begin
      ACatalogue.AddOrSetValue(lId, lStr);
    end;
    lId := '';
    lStr := '';
    lPart := ppNone;
  end;

begin
  lLines := TStringList.Create;
  try
    lLines.Text := AText;
    lPart := ppNone;
    for lLine in lLines do
    begin
      if lLine.StartsWith('msgid ') then
      begin
        Flush;
        lPart := ppId;
        lId := QuotedPoValue(Copy(lLine, 7, MaxInt));
      end
      else if lLine.StartsWith('msgstr ') then
      begin
        lPart := ppStr;
        lStr := QuotedPoValue(Copy(lLine, 8, MaxInt));
      end
      else if Trim(lLine).StartsWith('"') then
      begin
        case lPart of
          ppId: lId := lId + QuotedPoValue(lLine);
          ppStr: lStr := lStr + QuotedPoValue(lLine);
        end;
      end
      else if Trim(lLine) = '' then
      begin
        Flush;
      end;
      // Commentaar (#) wordt overgeslagen.
    end;
    Flush;
  finally
    FreeAndNil(lLines);
  end;
end;

function LoadCatalogueResource(const AResource: string): string;
var
  lBytes: TBytes;
  lStream: TResourceStream;
begin
  Result := '';
  if FindResource(HInstance, PChar(AResource), RT_RCDATA) = 0 then
    exit;
  lStream := TResourceStream.Create(HInstance, AResource, RT_RCDATA);
  try
    SetLength(lBytes, lStream.Size);
    if Length(lBytes) > 0 then
    begin
      lStream.ReadBuffer(lBytes[0], Length(lBytes));
    end;
  finally
    FreeAndNil(lStream);
  end;
  Result := TEncoding.UTF8.GetString(lBytes);
  if Result.StartsWith(#$FEFF) then
  begin
    Delete(Result, 1, 1);
  end;
end;

procedure SetUiLanguage(const ACode: string);
var
  lText: string;
begin
  FreeAndNil(GCatalogue);
  GLanguageCode := scDutch;
  if not SameText(ACode, scEnglish) then
    exit;
  lText := LoadCatalogueResource(scEnglishResource);
  if lText = '' then
    exit;
  GCatalogue := TDictionary<string, string>.Create;
  ParsePoCatalogue(lText, GCatalogue);
  GLanguageCode := scEnglish;
end;

function UiLanguageCode: string;
begin
  Result := GLanguageCode;
end;

function _(const AText: string): string;
begin
  if (GCatalogue = nil) or not GCatalogue.TryGetValue(AText, Result) then
  begin
    Result := AText;
  end;
end;

initialization

finalization
  FreeAndNil(GCatalogue);

end.
