#import "Spotify.h"
#import "Thema.h"
#import "HTTPS.h"
#import "Apparaten.h"
#import <CommonCrypto/CommonDigest.h>
#import <Security/Security.h>

NSString *const SpotifyAanmeldingVeranderd = @"SpotifyAanmelding";
NSString *const SpotifySpelerVeranderd = @"SpotifySpeler";
NSString *const SpotifyTik = @"SpotifyTik";
NSString *const SpotifyRedirect = @"http://127.0.0.1:8888/callback";
static NSString *const RECHTEN = @"user-read-playback-state user-modify-playback-state user-read-currently-playing user-read-private "
  @"playlist-read-private playlist-read-collaborative playlist-modify-public playlist-modify-private user-library-read "
  @"user-library-modify user-follow-read user-follow-modify user-top-read user-read-recently-played";

NSString *Codeer(NSString *s) {
  return CFBridgingRelease(CFURLCreateStringByAddingPercentEscapes(NULL, (__bridge CFStringRef)(s ?: @""), NULL,
    CFSTR("!*'();:@&=+$,/?%#[]\" "), kCFStringEncodingUTF8));
}
static NSString *Base64URL(NSData *d) {
  NSString *s = [d base64EncodedStringWithOptions:0];
  s = [[s stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
  return [s stringByReplacingOccurrencesOfString:@"=" withString:@""];
}
static NSString *Willekeurig(int n) {
  NSMutableData *d = [NSMutableData dataWithLength:n];
  if (SecRandomCopyBytes(kSecRandomDefault, n, d.mutableBytes)) arc4random_buf(d.mutableBytes, n);
  return Base64URL(d);
}
static NSString *CacheMap(void) { return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject]; }
#define D [NSUserDefaults standardUserDefaults]

@implementation Spotify {
  NSMutableArray *_wachtOpToken;
  BOOL _vernieuwt, _haalt;
  CFAbsoluteTime _geblokkeerd, _opgehaald, _laatsteOpdracht;
  NSTimer *_timer;
  long long _basis;
  int _tikken;
  NSString *_favorietUri;
}
+ (Spotify *)deel { static Spotify *s; static dispatch_once_t t; dispatch_once(&t, ^{ s = [Spotify new]; }); return s; }
- (instancetype)init {
  if ((self = [super init])) { _wachtOpToken = [NSMutableArray array]; _herhaal = @"off"; }
  return self;
}
- (BOOL)aangemeld { return [D stringForKey:@"vernieuw"] != nil; }
- (NSString *)clientId { return [D stringForKey:@"clientId"]; }
- (void)setClientId:(NSString *)c { [D setObject:c forKey:@"clientId"]; [D synchronize]; }
- (NSString *)mijnId { return [D stringForKey:@"mijnId"]; }

#pragma mark Aanmelden
- (NSURL *)aanmeldURL {
  if (!self.clientId) return nil;
  // Dezelfde controlecode bewaren tot het aanmelden gelukt is, ook na herstarten
  NSString *v = [D stringForKey:@"pkce"], *st = [D stringForKey:@"state"];
  if (!v || !st) { v = Willekeurig(48); st = Willekeurig(12); [D setObject:v forKey:@"pkce"]; [D setObject:st forKey:@"state"]; [D synchronize]; }
  unsigned char h[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(v.UTF8String, (CC_LONG)strlen(v.UTF8String), h);
  NSString *u = [NSString stringWithFormat:@"https://accounts.spotify.com/authorize?response_type=code&client_id=%@&scope=%@&redirect_uri=%@&state=%@&code_challenge_method=S256&code_challenge=%@",
    Codeer(self.clientId), Codeer(RECHTEN), Codeer(SpotifyRedirect), st, Base64URL([NSData dataWithBytes:h length:sizeof h])];
  return [NSURL URLWithString:u];
}
- (void)token:(NSString *)vorm klaar:(void (^)(HTTPSAntwoord *a, id j))klaar {
  [HTTPS methode:@"POST" url:@"https://accounts.spotify.com/api/token" headers:@{@"Content-Type":@"application/x-www-form-urlencoded"}
            body:[vorm dataUsingEncoding:NSUTF8StringEncoding] klaar:^(HTTPSAntwoord *a) { klaar(a, a.json); }];
}
- (void)bewaarToken:(id)j {
  [D setObject:Tekst(j, @"access_token") forKey:@"toegang"];
  if (Tekst(j, @"refresh_token")) [D setObject:Tekst(j, @"refresh_token") forKey:@"vernieuw"];
  [D setDouble:CFAbsoluteTimeGetCurrent() + [Waarde(j, @"expires_in") doubleValue] - 60 forKey:@"tot"];
  [D synchronize];
}
- (void)rondAf:(NSString *)geplakt klaar:(void (^)(NSString *))klaar {
  NSString *t = [geplakt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  NSRange q = [t rangeOfString:@"?"];
  NSMutableDictionary *p = [NSMutableDictionary dictionary];
  if (q.location != NSNotFound) for (NSString *deel in [[t substringFromIndex:q.location + 1] componentsSeparatedByString:@"&"]) {
    NSArray *kv = [deel componentsSeparatedByString:@"="];
    if (kv.count == 2) p[kv[0]] = [kv[1] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: @"";
  }
  if (p[@"error"]) return klaar(@"Spotify heeft het aanmelden niet toegestaan. Probeer opnieuw en tik op Akkoord.");
  if (!p[@"code"]) return klaar(@"In dit adres staat geen code. Kopieer het hele adres na het aanmelden, met ?code= erin.");
  if (![p[@"state"] isEqual:[D stringForKey:@"state"]] || ![D stringForKey:@"pkce"])
    return klaar(@"Dit adres hoort bij een oudere poging. Meld opnieuw aan en kopieer het nieuwe adres.");
  NSString *vorm = [NSString stringWithFormat:@"grant_type=authorization_code&code=%@&redirect_uri=%@&client_id=%@&code_verifier=%@",
    Codeer(p[@"code"]), Codeer(SpotifyRedirect), Codeer(self.clientId), Codeer([D stringForKey:@"pkce"])];
  [self token:vorm klaar:^(HTTPSAntwoord *a, id j) {
    NSString *toegang = Tekst(j, @"access_token");
    if (a.status != 200 || !toegang || !Tekst(j, @"refresh_token")) {
      return klaar(a.status == 0 ? @"Geen verbinding met Spotify. Controleer het internet en probeer opnieuw." :
        [NSString stringWithFormat:@"Spotify weigerde de code (%@). Begin opnieuw met aanmelden.", Tekst(j, @"error_description") ?: Tekst(j, @"error") ?: @"onbekende fout"]);
    }
    [HTTPS methode:@"GET" url:@"https://api.spotify.com/v1/me" headers:@{@"Authorization":[@"Bearer " stringByAppendingString:toegang]} body:nil klaar:^(HTTPSAntwoord *m) {
      if (m.status == 403) return klaar(@"Spotify weigert dit account. Meld aan met hetzelfde Premium-account waarmee je de Client ID maakte.");
      if (Tekst(m.json, @"id")) [D setObject:Tekst(m.json, @"id") forKey:@"mijnId"];
      [D removeObjectForKey:@"pkce"]; [D removeObjectForKey:@"state"];
      self.aanmeldReden = nil;
      [self bewaarToken:j];
      klaar(nil);
      // Even wachten zodat de webpagina haar antwoord nog krijgt
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:SpotifyAanmeldingVeranderd object:nil];
      });
    }];
  }];
}
- (void)afmelden {
  for (NSString *k in @[@"toegang", @"vernieuw", @"tot", @"mijnId", @"pkce", @"state", @"apparaat"]) [D removeObjectForKey:k];
  [D synchronize];
  NSFileManager *fm = [NSFileManager defaultManager];
  for (NSString *f in [fm contentsOfDirectoryAtPath:CacheMap() error:NULL])
    if ([f hasPrefix:@"api-"]) [fm removeItemAtPath:[CacheMap() stringByAppendingPathComponent:f] error:NULL];
  [self stop];
  _nummer = nil; _apparaat = nil; _speelt = NO; _favoriet = NO; _favorietUri = nil;
  [[NSNotificationCenter defaultCenter] postNotificationName:SpotifyAanmeldingVeranderd object:nil];
}

#pragma mark API
// Eén vernieuwing tegelijk: Spotify geeft telkens een nieuwe vernieuwcode
- (void)metToken:(void (^)(NSString *token, NSString *fout))b {
  if (!self.aangemeld) return b(nil, @"Niet aangemeld");
  if ([D stringForKey:@"toegang"] && CFAbsoluteTimeGetCurrent() < [D doubleForKey:@"tot"]) return b([D stringForKey:@"toegang"], nil);
  [_wachtOpToken addObject:[b copy]];
  if (_vernieuwt) return;
  _vernieuwt = YES;
  NSString *oud = [D stringForKey:@"vernieuw"];
  NSString *vorm = [NSString stringWithFormat:@"grant_type=refresh_token&refresh_token=%@&client_id=%@", Codeer(oud), Codeer(self.clientId)];
  [self token:vorm klaar:^(HTTPSAntwoord *a, id j) {
    NSString *token = nil, *fout = nil;
    BOOL ongeldig = NO;
    if (![oud isEqual:[D stringForKey:@"vernieuw"]]) fout = @"Afgemeld";
    else if (a.status == 200 && Tekst(j, @"access_token")) { [self bewaarToken:j]; token = Tekst(j, @"access_token"); }
    else if ([Tekst(j, @"error") isEqual:@"invalid_grant"]) { ongeldig = YES; fout = @"Aanmelding verlopen"; }
    else fout = a.status == 0 ? @"Geen internetverbinding" : @"Spotify is even niet bereikbaar";
    self->_vernieuwt = NO;
    NSArray *w = [self->_wachtOpToken copy]; [self->_wachtOpToken removeAllObjects];
    for (void (^x)(NSString *, NSString *) in w) x(token, fout);
    if (ongeldig) {
      self.aanmeldReden = @"Je aanmelding is verlopen (Spotify vraagt dit om de zes maanden). Meld opnieuw aan.";
      [self afmelden];
    }
  }];
}
- (void)api:(NSString *)m pad:(NSString *)pad body:(id)body klaar:(void (^)(id, NSString *, NSInteger))klaar {
  [self api:m pad:pad body:body opnieuw:YES klaar:klaar];
}
- (void)api:(NSString *)m pad:(NSString *)pad body:(id)body opnieuw:(BOOL)opnieuw klaar:(void (^)(id, NSString *, NSInteger))klaar {
  CFAbsoluteTime wacht = _geblokkeerd - CFAbsoluteTimeGetCurrent();
  if (wacht > 0) { if (klaar) klaar(nil, [NSString stringWithFormat:@"Spotify vraagt even te wachten (nog %d s)", (int)wacht + 1], 429); return; }
  [self metToken:^(NSString *token, NSString *fout) {
    if (!token) { if (klaar) klaar(nil, fout, 0); return; }
    NSString *url = [pad hasPrefix:@"https://"] ? pad : [@"https://api.spotify.com/v1" stringByAppendingString:pad];
    NSMutableDictionary *h = [NSMutableDictionary dictionaryWithObject:[@"Bearer " stringByAppendingString:token] forKey:@"Authorization"];
    NSData *data = nil;
    if (body) { data = [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL]; h[@"Content-Type"] = @"application/json"; }
    [HTTPS methode:m url:url headers:h body:data klaar:^(HTTPSAntwoord *a) {
      if (a.status == 401 && opnieuw) { [D setDouble:0 forKey:@"tot"]; [self api:m pad:pad body:body opnieuw:NO klaar:klaar]; return; }
      NSString *f = nil;
      if (a.status == 0 || a.fout) f = @"Geen internetverbinding";
      else if (a.status == 429) {
        int s = MAX(5, [a.headers[@"retry-after"] intValue]);
        self->_geblokkeerd = CFAbsoluteTimeGetCurrent() + s;
        f = s > 120 ? @"De limiet van je Spotify-ontwikkelaarsaccount is bereikt. Probeer later opnieuw." : @"Te veel verzoeken, even wachten.";
      } else if (a.status >= 400) {
        NSString *reden = Tekst(a.json, @"error.reason"), *tekst = Tekst(a.json, @"error.message");
        if ([reden isEqual:@"PREMIUM_REQUIRED"]) f = @"Hiervoor is Spotify Premium nodig.";
        else if ([reden isEqual:@"NO_ACTIVE_DEVICE"]) f = @"Geen actief apparaat";
        else if (a.status == 403) f = [NSString stringWithFormat:@"Spotify staat dit niet toe%@%@", tekst ? @": " : @".", tekst ?: @""];
        else f = [NSString stringWithFormat:@"Spotify-fout %d%@%@", (int)a.status, tekst ? @": " : @"", tekst ?: @""];
      }
      if (klaar) klaar(f ? nil : a.json, f, a.status);
    }];
  }];
}
- (void)haal:(NSString *)pad klaar:(void (^)(id, NSString *, NSInteger, BOOL))klaar {
  const char *s = pad.UTF8String; unsigned char h[CC_SHA1_DIGEST_LENGTH]; CC_SHA1(s, (CC_LONG)strlen(s), h);
  NSMutableString *n = [NSMutableString stringWithString:@"api-"];
  for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) [n appendFormat:@"%02x", h[i]];
  NSString *bestand = [CacheMap() stringByAppendingPathComponent:n];
  [self api:@"GET" pad:pad body:nil klaar:^(id json, NSString *fout, NSInteger status) {
    if (json) { [[NSJSONSerialization dataWithJSONObject:json options:0 error:NULL] writeToFile:bestand atomically:YES]; return klaar(json, nil, status, NO); }
    if (fout && (status == 0 || status == 429 || status >= 500)) {
      NSData *d = [NSData dataWithContentsOfFile:bestand];
      id oud = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil;
      if (oud) return klaar(oud, fout, status, YES);
    }
    klaar(nil, fout, status, NO);
  }];
}

#pragma mark Speler
- (void)meld { [[NSNotificationCenter defaultCenter] postNotificationName:SpotifySpelerVeranderd object:nil]; }
- (long long)duur { return [Waarde(_nummer, @"duration_ms") longLongValue]; }
- (long long)positie {
  long long p = _basis + (_speelt ? (long long)((CFAbsoluteTimeGetCurrent() - _opgehaald) * 1000) : 0);
  return self.duur ? MIN(p, self.duur) : 0;
}
- (void)zetPositie:(long long)p { _basis = p; _opgehaald = CFAbsoluteTimeGetCurrent(); }
- (void)start {
  if (!self.aangemeld || _timer) return;
  _timer = [NSTimer timerWithTimeInterval:1 target:self selector:@selector(tik) userInfo:nil repeats:YES];
  [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
  [self ververs];
}
- (void)stop { [_timer invalidate]; _timer = nil; }
- (void)tik {
  _tikken++;
  [[NSNotificationCenter defaultCenter] postNotificationName:SpotifyTik object:nil];
  BOOL einde = _speelt && self.duur && self.positie >= self.duur;
  if (_tikken >= (_speelt ? 5 : 15) || (einde && _tikken >= 2)) [self ververs];
}
- (void)ververs {
  _tikken = 0;
  if (_haalt || !self.aangemeld) return;
  _haalt = YES;
  CFAbsoluteTime gevraagd = CFAbsoluteTimeGetCurrent();
  [self api:@"GET" pad:@"/me/player?additional_types=track,episode" body:nil klaar:^(id j, NSString *fout, NSInteger status) {
    self->_haalt = NO;
    if (fout || gevraagd < self->_laatsteOpdracht) return; // antwoord van vóór een knopdruk negeren
    if (status == 204 || !j) {
      [self zetPositie:self.positie]; self->_speelt = NO; self->_apparaat = nil; [self meld]; return;
    }
    self->_speelt = [Waarde(j, @"is_playing") boolValue];
    self->_shuffle = [Waarde(j, @"shuffle_state") boolValue];
    self->_herhaal = Tekst(j, @"repeat_state") ?: @"off";
    self->_apparaat = Waarde(j, @"device");
    if (Waarde(j, @"item")) self->_nummer = Waarde(j, @"item");
    [self zetPositie:[Waarde(j, @"progress_ms") longLongValue]];
    [self meld];
    [self kijkFavoriet];
  }];
}
- (void)straksVerversen {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(ververs) object:nil];
  [self performSelector:@selector(ververs) withObject:nil afterDelay:0.9];
}
- (void)kijkFavoriet {
  NSString *uri = Tekst(_nummer, @"uri");
  if (!uri || [uri isEqual:_favorietUri]) return;
  _favorietUri = uri; _favoriet = NO; [self meld];
  [self bevat:uri klaar:^(BOOL ja) { if ([uri isEqual:self->_favorietUri]) { self->_favoriet = ja; [self meld]; } }];
}
- (void)bevat:(NSString *)uri klaar:(void (^)(BOOL))klaar {
  [self api:@"GET" pad:[@"/me/library/contains?uris=" stringByAppendingString:Codeer(uri)] body:nil klaar:^(id j, NSString *f, NSInteger s) {
    if ([j isKindOfClass:[NSArray class]] && [j count]) klaar([j[0] boolValue]);
  }];
}
- (void)bibliotheek:(BOOL)bewaren uri:(NSString *)uri klaar:(void (^)(BOOL))klaar {
  [self api:bewaren ? @"PUT" : @"DELETE" pad:[@"/me/library?uris=" stringByAppendingString:Codeer(uri)] body:nil klaar:^(id j, NSString *f, NSInteger s) {
    if (f) Melding(f);
    else if ([uri isEqual:self->_favorietUri]) { self->_favoriet = bewaren; [self meld]; }
    if (klaar) klaar(!f);
  }];
}
- (void)wisselFavoriet {
  NSString *uri = Tekst(_nummer, @"uri"); if (!uri) return;
  BOOL nieuw = !_favoriet;
  [self bibliotheek:nieuw uri:uri klaar:^(BOOL ok) { if (ok) Melding(nieuw ? @"Bewaard bij je favorieten" : @"Uit je favorieten verwijderd"); }];
}

// Stuurt een opdracht; is er geen actief apparaat, dan wordt er een gekozen
- (void)opdracht:(NSString *)m pad:(NSString *)pad body:(id)body daarna:(void (^)(void))daarna {
  _laatsteOpdracht = CFAbsoluteTimeGetCurrent();
  [self api:m pad:pad body:body klaar:^(id j, NSString *fout, NSInteger status) {
    if (status == 404) { [self zoekApparaat:m pad:pad body:body daarna:daarna]; return; }
    if (fout) { Melding(fout); [self ververs]; return; }
    if (daarna) daarna();
    [self straksVerversen];
  }];
}
- (void)zoekApparaat:(NSString *)m pad:(NSString *)pad body:(id)body daarna:(void (^)(void))daarna {
  [self api:@"GET" pad:@"/me/player/devices" body:nil klaar:^(id j, NSString *fout, NSInteger s) {
    if (fout) { Melding(fout); return; }
    NSMutableArray *a = [NSMutableArray array];
    for (id d in Reeks(j, @"devices")) if (Tekst(d, @"id") && ![Waarde(d, @"is_restricted") boolValue]) [a addObject:d];
    NSString *keuze = nil;
    for (id d in a) if ([Tekst(d, @"id") isEqual:[D stringForKey:@"apparaat"]]) keuze = Tekst(d, @"id");
    if (!keuze && a.count == 1) keuze = Tekst(a[0], @"id");
    void (^doe)(NSString *) = ^(NSString *apparaatId) {
      NSString *p = [NSString stringWithFormat:@"%@%@device_id=%@", pad, [pad rangeOfString:@"?"].location != NSNotFound ? @"&" : @"?", Codeer(apparaatId)];
      self->_laatsteOpdracht = CFAbsoluteTimeGetCurrent();
      [self api:m pad:p body:body klaar:^(id j2, NSString *f2, NSInteger s2) {
        if (f2) { Melding(f2); return; }
        if (daarna) daarna();
        [self straksVerversen];
      }];
    };
    if (keuze) doe(keuze);
    else [Apparaten toon:doe];
  }];
}
- (void)speelPauze {
  if (_speelt) {
    [self zetPositie:self.positie]; _speelt = NO; [self meld];
    [self opdracht:@"PUT" pad:@"/me/player/pause" body:nil daarna:nil];
  } else [self opdracht:@"PUT" pad:@"/me/player/play" body:nil daarna:^{ [self zetPositie:self.positie]; self->_speelt = YES; [self meld]; }];
}
- (void)volgende { [self opdracht:@"POST" pad:@"/me/player/next" body:nil daarna:nil]; }
- (void)vorige { [self opdracht:@"POST" pad:@"/me/player/previous" body:nil daarna:nil]; }
- (void)spring:(long long)ms {
  [self zetPositie:ms];
  [self opdracht:@"PUT" pad:[NSString stringWithFormat:@"/me/player/seek?position_ms=%lld", ms] body:nil daarna:nil];
}
- (void)zetShuffle:(BOOL)aan daarna:(void (^)(void))daarna {
  _shuffle = aan; [self meld];
  [self opdracht:@"PUT" pad:[@"/me/player/shuffle?state=" stringByAppendingString:aan ? @"true" : @"false"] body:nil daarna:daarna];
}
- (void)wisselHerhaal {
  _herhaal = [_herhaal isEqual:@"off"] ? @"context" : [_herhaal isEqual:@"context"] ? @"track" : @"off";
  [self meld];
  [self opdracht:@"PUT" pad:[@"/me/player/repeat?state=" stringByAppendingString:_herhaal] body:nil daarna:nil];
}
- (void)zetVolume:(int)p {
  if (_apparaat) { NSMutableDictionary *d = [_apparaat mutableCopy]; d[@"volume_percent"] = @(p); _apparaat = d; }
  [self opdracht:@"PUT" pad:[NSString stringWithFormat:@"/me/player/volume?volume_percent=%d", p] body:nil daarna:nil];
}
- (void)speel:(NSDictionary *)body {
  [self opdracht:@"PUT" pad:@"/me/player/play" body:body daarna:^{ [self zetPositie:0]; self->_speelt = YES; [self meld]; }];
}
- (void)aanWachtrij:(NSString *)uri {
  [self opdracht:@"POST" pad:[@"/me/player/queue?uri=" stringByAppendingString:Codeer(uri)] body:nil daarna:^{ Melding(@"Toegevoegd aan de wachtrij"); }];
}
- (void)kiesApparaat:(NSString *)apparaatId {
  [D setObject:apparaatId forKey:@"apparaat"];
  _laatsteOpdracht = CFAbsoluteTimeGetCurrent();
  [self api:@"PUT" pad:@"/me/player" body:@{@"device_ids":@[apparaatId], @"play":@(_speelt)} klaar:^(id j, NSString *f, NSInteger s) {
    if (f) Melding(f); else [self straksVerversen];
  }];
}
@end
