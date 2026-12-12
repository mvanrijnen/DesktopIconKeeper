unit IconKeeper.Core.UpdateCheck;

{ Versiecontrole: vraagt GitHub welke release de nieuwste is en vergelijkt die met deze exe
  (overgenomen uit RDCManagerX, RdcmX.UpdateCheck).

  - Eerst HTTPS GET https://github.com/mvanrijnen/DesktopIconKeeper/releases/latest/download/version.json,
    een klein bestand bij elke release (tools\make-release.ps1). GitHub telt de downloads van release-bestanden,
    dus de teller van version.json is het aantal versiecontroles (per dag vastgelegd door
    .github/workflows/stats.yml). GitHub stuurt die download door naar zijn bestandsserver; doorverwijzingen
    alleen via https, en het eindadres moet github.com of *.githubusercontent.com zijn.
    Zonder dat bestand (oudere releases) of bij een fout: de API, HTTPS GET
    https://api.github.com/repos/mvanrijnen/DesktopIconKeeper/releases/latest, zonder doorverwijzingen.
  - WinHTTP controleert de certificaten. User-Agent "DesktopIconKeeper" (GitHub eist er een; er zitten geen
    gebruikersgegevens in). GitHub ziet alleen het IP-adres van deze pc.
  - Er wordt niets gedownload of uitgevoerd: het resultaat is alleen een versienummer en de releasepagina, die de
    gebruiker in de browser kan openen. De pagina uit het antwoord wordt alleen gebruikt als het de releasepagina
    van deze repository is.
  - WinHTTP wordt hier "delayed" geïmporteerd: System.Net.HttpClient importeert winhttp.dll statisch, en dan kan
    de loader bij het starten een winhttp.dll naast de exe oppikken.
  - Geen VCL: blokkerend, bedoeld voor een achtergrondthread. }

interface

type
  /// <summary>De nieuwste release volgens GitHub.</summary>
  TLatestRelease = record
    /// <summary>yyyy.mm.dd.xxx (zonder de "v" van de tag).</summary>
    Version: string;
    /// <summary>Releasepagina op GitHub (altijd onder TUpdateCheck.scReleasesUrl).</summary>
    PageUrl: string;
  end;

  /// <summary>Versiecontrole tegen de releases op GitHub.</summary>
  TUpdateCheck = class
  public
    const
      /// <summary>De releases van deze repository.</summary>
      scReleasesUrl = 'https://github.com/mvanrijnen/DesktopIconKeeper/releases';
    /// <summary>Vraagt GitHub om de nieuwste release (blokkeert tot ongeveer 15 s per verzoek; roep aan vanuit een achtergrondthread).</summary>
    class function FetchLatestRelease(out ARelease: TLatestRelease; out AError: string): Boolean; static;
    /// <summary>Leest tag_name en html_url uit het antwoord. False als de tag geen versie "vyyyy.mm.dd.xxx" is;
    /// een pagina buiten scReleasesUrl wordt vervangen door de pagina van de nieuwste release.</summary>
    class function ParseLatestRelease(const AJson: string; out ARelease: TLatestRelease): Boolean; static;
    /// <summary>Vergelijkt twee versies yyyy.mm.dd.xxx per deel: &lt; 0, 0 of &gt; 0. Ongeldige delen tellen als 0.</summary>
    class function CompareVersions(const ALeft, ARight: string): Integer; static;
    /// <summary>Heeft AVersion de vorm yyyy.mm.dd.xxx (vier numerieke delen)?</summary>
    class function IsVersion(const AVersion: string): Boolean; static;
    /// <summary>Mag de download van version.json op AUrl eindigen (https, github.com of *.githubusercontent.com)?</summary>
    class function IsAllowedDownloadUrl(const AUrl: string): Boolean; static;
    /// <summary>De versie van deze exe als yyyy.mm.dd.xxx uit de versie-info; leeg als die ontbreekt.</summary>
    class function GetAppVersion: string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.JSON,
  System.SysUtils,
  IconKeeper.Core.Lang;

{$WARN SYMBOL_PLATFORM OFF}

type
  HINTERNET = Pointer;

const
  scWinHttp = 'winhttp.dll';
  cWinHttpAccessTypeAutomaticProxy = 4;
  cWinHttpAccessTypeDefaultProxy = 0;
  cWinHttpFlagSecure = $00800000;
  cWinHttpQueryStatusCode = 19;
  cWinHttpQueryFlagNumber = $20000000;
  cWinHttpOptionRedirectPolicy = 88;
  cWinHttpRedirectPolicyNever = 0;
  cWinHttpRedirectPolicyDisallowHttpsToHttp = 1;
  cWinHttpOptionUrl = 34;
  cHttpsPort = 443;
  cHttpOk = 200;
  cResolveTimeoutMs = 10000;
  cConnectTimeoutMs = 10000;
  cSendTimeoutMs = 10000;
  cReceiveTimeoutMs = 15000;
  cMaxAnswer = 1024 * 1024;
  cVersionPartCount = 4;
  cMaxVersionPartLength = 5;
  scUserAgent = 'DesktopIconKeeper';
  scApiHost = 'api.github.com';
  scApiPath = '/repos/mvanrijnen/DesktopIconKeeper/releases/latest';
  scDownloadHost = 'github.com';
  scVersionAssetPath = '/mvanrijnen/DesktopIconKeeper/releases/latest/download/version.json';
  scAcceptHeader = 'Accept: application/vnd.github+json, application/octet-stream';
  scGetVerb = 'GET';
  scHttps = 'https://';
  scGitHubHost = 'github.com';
  scAssetHostSuffix = '.githubusercontent.com';
  scTagPrefix = 'v';
  scTagPath = '/tag/';
  scLatestPath = '/latest';
  scJsonTagName = 'tag_name';
  scJsonHtmlUrl = 'html_url';
  scHttpStatus = 'HTTP %d';
  scVersionFormat = '%d.%.2d.%.2d.%.3d';

resourcestring
  rsUnknownRedirect = 'doorverwezen naar een onbekende server';
  rsAnswerTooLarge = 'antwoord te groot';
  rsNoVersionInAnswer = 'geen versie in het antwoord';

function WinHttpOpen(AAgent: PWideChar; AAccessType: DWORD; AProxy, AProxyBypass: PWideChar; AFlags: DWORD): HINTERNET; stdcall; external scWinHttp name 'WinHttpOpen' delayed;
function WinHttpConnect(ASession: HINTERNET; AServer: PWideChar; APort: Word; AReserved: DWORD): HINTERNET; stdcall; external scWinHttp name 'WinHttpConnect' delayed;
function WinHttpOpenRequest(AConnect: HINTERNET; AVerb, AObject, AVersion, AReferrer: PWideChar; AAcceptTypes: Pointer; AFlags: DWORD): HINTERNET; stdcall; external scWinHttp name 'WinHttpOpenRequest' delayed;
function WinHttpSetTimeouts(AHandle: HINTERNET; AResolve, AConnect, ASend, AReceive: Integer): BOOL; stdcall; external scWinHttp name 'WinHttpSetTimeouts' delayed;
function WinHttpSetOption(AHandle: HINTERNET; AOption: DWORD; ABuffer: Pointer; ALength: DWORD): BOOL; stdcall; external scWinHttp name 'WinHttpSetOption' delayed;
function WinHttpSendRequest(ARequest: HINTERNET; AHeaders: PWideChar; AHeadersLength: DWORD; AOptional: Pointer; AOptionalLength, ATotalLength: DWORD; AContext: NativeUInt): BOOL; stdcall; external scWinHttp name 'WinHttpSendRequest' delayed;
function WinHttpReceiveResponse(ARequest: HINTERNET; AReserved: Pointer): BOOL; stdcall; external scWinHttp name 'WinHttpReceiveResponse' delayed;
function WinHttpQueryHeaders(ARequest: HINTERNET; AInfoLevel: DWORD; AName: PWideChar; ABuffer: Pointer; var ABufferLength: DWORD; AIndex: PDWORD): BOOL; stdcall; external scWinHttp name 'WinHttpQueryHeaders' delayed;
function WinHttpReadData(ARequest: HINTERNET; ABuffer: Pointer; AToRead: DWORD; var ARead: DWORD): BOOL; stdcall; external scWinHttp name 'WinHttpReadData' delayed;
function WinHttpQueryOption(AHandle: HINTERNET; AOption: DWORD; ABuffer: Pointer; var ALength: DWORD): BOOL; stdcall; external scWinHttp name 'WinHttpQueryOption' delayed;
function WinHttpCloseHandle(AHandle: HINTERNET): BOOL; stdcall; external scWinHttp name 'WinHttpCloseHandle' delayed;

function IsDigits(const AText: string): Boolean;
var
  lChar: Char;
begin
  // TryStrToInt alleen accepteert ook '0x7', '$7' en een teken.
  Result := AText <> '';
  for lChar in AText do
  begin
    if not CharInSet(lChar, ['0'..'9']) then
      exit(False);
  end;
end;

function GetVersionParts(const AVersion: string; out AParts: TArray<Integer>): Boolean;
var
  lTexts: TArray<string>;
  i: Integer;
begin
  lTexts := AVersion.Split(['.']);
  SetLength(AParts, cVersionPartCount);
  Result := Length(lTexts) = cVersionPartCount;
  for i := 0 to cVersionPartCount - 1 do
  begin
    if (i >= Length(lTexts)) or not IsDigits(lTexts[i]) or (Length(lTexts[i]) > cMaxVersionPartLength)
      or not TryStrToInt(lTexts[i], AParts[i]) then
    begin
      AParts[i] := 0;
      Result := False;
    end;
  end;
end;

class function TUpdateCheck.IsVersion(const AVersion: string): Boolean;
var
  lParts: TArray<Integer>;
begin
  Result := GetVersionParts(AVersion, lParts);
end;

class function TUpdateCheck.CompareVersions(const ALeft, ARight: string): Integer;
var
  lLeft: TArray<Integer>;
  lRight: TArray<Integer>;
  i: Integer;
begin
  GetVersionParts(ALeft, lLeft);
  GetVersionParts(ARight, lRight);
  for i := 0 to cVersionPartCount - 1 do
  begin
    if lLeft[i] <> lRight[i] then
      exit(lLeft[i] - lRight[i]);
  end;
  Result := 0;
end;

class function TUpdateCheck.ParseLatestRelease(const AJson: string; out ARelease: TLatestRelease): Boolean;
var
  lRoot: TJSONValue;
  lTag: string;
  lUrl: string;
begin
  ARelease := Default(TLatestRelease);
  Result := False;
  lRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (lRoot is TJSONObject) then
      exit;
    lTag := TJSONObject(lRoot).GetValue<string>(scJsonTagName, '');
    lUrl := TJSONObject(lRoot).GetValue<string>(scJsonHtmlUrl, '');
  finally
    FreeAndNil(lRoot);
  end;
  if not lTag.StartsWith(scTagPrefix) or not IsVersion(Copy(lTag, Length(scTagPrefix) + 1, MaxInt)) then
    exit;
  ARelease.Version := Copy(lTag, Length(scTagPrefix) + 1, MaxInt);
  // Alleen ooit de releasepagina van deze repository (geen andere site, geen tekens die de URL veranderen).
  if lUrl = scReleasesUrl + scTagPath + lTag then
  begin
    ARelease.PageUrl := lUrl;
  end
  else
  begin
    ARelease.PageUrl := scReleasesUrl + scLatestPath;
  end;
  Result := True;
end;

class function TUpdateCheck.IsAllowedDownloadUrl(const AUrl: string): Boolean;
var
  lHost: string;
  lRest: string;
begin
  // Waar een download van een release-bestand na de doorverwijzingen van GitHub mag eindigen: github.com zelf
  // of zijn bestandsservers (objects.githubusercontent.com, release-assets.githubusercontent.com). Alleen https.
  if not AUrl.StartsWith(scHttps, True) then
    exit(False);
  lRest := Copy(AUrl, Length(scHttps) + 1, MaxInt);
  lHost := LowerCase(Copy(lRest, 1, Pos('/', lRest + '/') - 1));
  Result := (lHost = scGitHubHost)
    or (lHost.EndsWith(scAssetHostSuffix) and not lHost.Contains('@') and not lHost.Contains(':'));
end;

class function TUpdateCheck.GetAppVersion: string;
var
  lHandle: DWORD;
  lSize: DWORD;
  lBuffer: TBytes;
  lInfo: PVSFixedFileInfo;
  lInfoSize: UINT;
begin
  Result := '';
  lSize := GetFileVersionInfoSize(PChar(ParamStr(0)), lHandle);
  if lSize = 0 then
    exit;
  SetLength(lBuffer, lSize);
  if not GetFileVersionInfo(PChar(ParamStr(0)), 0, lSize, @lBuffer[0]) then
    exit;
  if not VerQueryValue(@lBuffer[0], '\', Pointer(lInfo), lInfoSize) or (lInfoSize < SizeOf(TVSFixedFileInfo)) then
    exit;
  Result := Format(scVersionFormat, [HiWord(lInfo.dwFileVersionMS), LoWord(lInfo.dwFileVersionMS),
    HiWord(lInfo.dwFileVersionLS), LoWord(lInfo.dwFileVersionLS)]);
end;

function HttpsGet(const ASession: HINTERNET; const AHost, APath: string; const AFollowRedirects: Boolean;
  out ABody: string; out AError: string): Boolean;
var
  lAnswer: TBytes;
  lChunk: array[0..8191] of Byte;
  lConnect: HINTERNET;
  lRequest: HINTERNET;
  lPolicy: DWORD;
  lRead: DWORD;
  lSize: DWORD;
  lStatus: DWORD;
  lUrl: array[0..2047] of Char;
begin
  ABody := '';
  AError := '';
  Result := False;
  lRequest := nil;
  lConnect := WinHttpConnect(ASession, PChar(AHost), cHttpsPort, 0);
  try
    if lConnect <> nil then
    begin
      lRequest := WinHttpOpenRequest(lConnect, scGetVerb, PChar(APath), nil, nil, nil, cWinHttpFlagSecure);
    end;
    if lRequest = nil then
    begin
      AError := SysErrorMessage(GetLastError);
      exit;
    end;
    // Doorverwijzingen alleen voor het release-bestand (github.com -> bestandsserver), en nooit van https naar http.
    if AFollowRedirects then
    begin
      lPolicy := cWinHttpRedirectPolicyDisallowHttpsToHttp;
    end
    else
    begin
      lPolicy := cWinHttpRedirectPolicyNever;
    end;
    WinHttpSetOption(lRequest, cWinHttpOptionRedirectPolicy, @lPolicy, SizeOf(lPolicy));
    if not WinHttpSendRequest(lRequest, scAcceptHeader, DWORD(-1), nil, 0, 0, 0)
      or not WinHttpReceiveResponse(lRequest, nil) then
    begin
      AError := SysErrorMessage(GetLastError);
      exit;
    end;
    lSize := SizeOf(lStatus);
    lStatus := 0;
    if not WinHttpQueryHeaders(lRequest, cWinHttpQueryStatusCode or cWinHttpQueryFlagNumber, nil, @lStatus, lSize, nil)
      or (lStatus <> cHttpOk) then
    begin
      AError := Format(scHttpStatus, [lStatus]);
      exit;
    end;
    if AFollowRedirects then
    begin
      lSize := SizeOf(lUrl);
      FillChar(lUrl, SizeOf(lUrl), 0);
      if not WinHttpQueryOption(lRequest, cWinHttpOptionUrl, @lUrl[0], lSize)
        or not TUpdateCheck.IsAllowedDownloadUrl(lUrl) then
      begin
        AError := _(rsUnknownRedirect);
        exit;
      end;
    end;
    lAnswer := nil;
    repeat
      lRead := 0;
      if not WinHttpReadData(lRequest, @lChunk[0], SizeOf(lChunk), lRead) then
      begin
        AError := SysErrorMessage(GetLastError);
        exit;
      end;
      if lRead > 0 then
      begin
        SetLength(lAnswer, Length(lAnswer) + Integer(lRead));
        Move(lChunk[0], lAnswer[Length(lAnswer) - Integer(lRead)], lRead);
      end;
    until (lRead = 0) or (Length(lAnswer) > cMaxAnswer);
    if Length(lAnswer) > cMaxAnswer then
    begin
      AError := _(rsAnswerTooLarge);
      exit;
    end;
    ABody := TEncoding.UTF8.GetString(lAnswer);
    Result := True;
  finally
    if lRequest <> nil then
    begin
      WinHttpCloseHandle(lRequest);
    end;
    if lConnect <> nil then
    begin
      WinHttpCloseHandle(lConnect);
    end;
  end;
end;

class function TUpdateCheck.FetchLatestRelease(out ARelease: TLatestRelease; out AError: string): Boolean;
var
  lBody: string;
  lError: string;
  lSession: HINTERNET;
begin
  ARelease := Default(TLatestRelease);
  AError := '';
  Result := False;
  try
    // Automatische proxy (Windows 8.1 en later), dezelfde als de browser gebruikt.
    lSession := WinHttpOpen(scUserAgent, cWinHttpAccessTypeAutomaticProxy, nil, nil, 0);
    if lSession = nil then
    begin
      lSession := WinHttpOpen(scUserAgent, cWinHttpAccessTypeDefaultProxy, nil, nil, 0);
    end;
  except
    on E: Exception do
    begin
      // winhttp.dll niet te laden (delayed import).
      AError := E.Message;
      exit;
    end;
  end;
  if lSession = nil then
  begin
    AError := SysErrorMessage(GetLastError);
    exit;
  end;
  try
    WinHttpSetTimeouts(lSession, cResolveTimeoutMs, cConnectTimeoutMs, cSendTimeoutMs, cReceiveTimeoutMs);
    // Eerst version.json van de nieuwste release: GitHub telt de downloads daarvan, de enige manier om te zien
    // hoeveel versiecontroles er zijn. Een release zonder dat bestand (of een fout) valt terug op de API.
    if HttpsGet(lSession, scDownloadHost, scVersionAssetPath, True, lBody, lError) and ParseLatestRelease(lBody, ARelease) then
      exit(True);
    if HttpsGet(lSession, scApiHost, scApiPath, False, lBody, AError) then
    begin
      Result := ParseLatestRelease(lBody, ARelease);
      if not Result then
      begin
        AError := _(rsNoVersionInAnswer);
      end;
    end;
  finally
    WinHttpCloseHandle(lSession);
  end;
end;

end.
