// De aanmeldpagina van Spotify werkt niet in de oude Safari van iOS 8.
// Daarom serveert de iPad een klein webpaginaatje: je meldt aan op telefoon of computer.
#import "Aanmelden.h"
#import "Spotify.h"
#import "Thema.h"
#import "Server.h"
#import <CoreImage/CoreImage.h>

static BOOL GeldigeId(NSString *s) {
  return s.length == 32 && [s rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"] invertedSet]].location == NSNotFound;
}
static NSString *Schoon(NSString *s) { return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @""; }
static NSString *Html(NSString *s) {
  return [[s stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"] stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
}

static NSString *Pagina(NSString *melding, BOOL klaar) {
  NSString *cid = [Spotify deel].clientId;
  if (!GeldigeId(cid)) cid = @"";
  NSMutableString *h = [NSMutableString stringWithString:@"<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width,initial-scale=1'><title>Spotispeler aanmelden</title>"
    @"<style>body{background:#121212;color:#f4f1ea;font:16px/1.45 -apple-system,Roboto,sans-serif;max-width:520px;margin:0 auto;padding:16px}"
    @"input,textarea{box-sizing:border-box;width:100%;font-size:16px;padding:10px;border-radius:8px;border:0;margin:6px 0}"
    @"button{background:#2ed47a;border:0;border-radius:24px;padding:12px 24px;font-size:16px;font-weight:bold;width:100%}a{color:#2ed47a}code{background:#333;padding:2px 4px;word-break:break-all}</style>"];
  if (melding) [h appendFormat:@"<p style='background:#333;padding:12px;border-radius:8px'><b>%@</b></p>", Html(melding)];
  if (klaar) return h;
  [h appendFormat:@"<h2>1. Client ID (eenmalig)</h2><p>Open <a href='https://developer.spotify.com/dashboard' target=_blank>developer.spotify.com/dashboard</a>, meld aan met je Premium-account en kies <b>Create app</b>. "
    @"Vul een naam en omschrijving in, zet bij <b>Redirect URI</b> exact <code>%@</code> (tik op Add), vink <b>Web API</b> aan en bewaar. Kopieer daarna de <b>Client ID</b>.</p>"
    @"<h2>2. Aanmelden bij Spotify</h2><form action='/start' method=get target=_blank><input name=id placeholder='Plak hier je Client ID' value='%@' autocomplete=off autocapitalize=off autocorrect=off><button>Aanmelden bij Spotify</button></form>"
    @"<p>Na <b>Akkoord</b> krijg je een foutpagina (\"kan geen verbinding maken\"). <b>Dat hoort zo.</b> Kopieer het hele adres uit de adresbalk, dat begint met <code>127.0.0.1:8888/callback</code>, en kom terug naar deze pagina.</p>"
    @"<h2>3. Adres terugplakken</h2><form action='/klaar' method=post><textarea name=url rows=5 placeholder='Plak hier het adres'></textarea><button>Afronden</button></form>", SpotifyRedirect, cid];
  return h;
}

@interface Aanmelden () <UITextFieldDelegate>
@end
@implementation Aanmelden {
  UIScrollView *_rol;
  UILabel *_titel, *_uitleg, *_adres, *_status, *_zelf;
  UIImageView *_qr;
  UITextField *_id, *_url;
  UIButton *_kopieer, *_afrond;
  Server *_server;
  CGFloat _toetsen;
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = KleurAchter();
  _rol = [UIScrollView new]; [self.view addSubview:_rol];
  _titel = Label(Vet(32), KleurTekst()); _titel.text = @"Aanmelden bij Spotify";
  _uitleg = Label(Letter(17), KleurGrijs()); _uitleg.numberOfLines = 0;
  _uitleg.text = @"Scan de code met je telefoon, of typ het adres in de browser van je telefoon of computer (zelfde wifi als deze iPad). Die pagina helpt je in drie stappen. Je hebt Spotify Premium nodig.";
  _qr = [UIImageView new];
  _adres = Label(Vet(26), KleurAccent());
  _status = Label(Vet(16), KleurTekst()); _status.numberOfLines = 0;
  _status.text = [Spotify deel].aanmeldReden;
  _zelf = Label(Letter(13), KleurGrijs()); _zelf.numberOfLines = 0;
  _zelf.text = [NSString stringWithFormat:@"Lukt de pagina niet? Vul hier je Client ID in, kopieer de aanmeldlink, open die elders en plak daarna het adres dat begint met %@", SpotifyRedirect];
  _id = [self veld:@"Client ID (32 tekens)"]; _id.text = [Spotify deel].clientId;
  _url = [self veld:@"Geplakt adres na aanmelden"];
  _kopieer = Pil(@"Kopieer aanmeldlink", NO); [_kopieer addTarget:self action:@selector(kopieer) forControlEvents:UIControlEventTouchUpInside];
  _afrond = Pil(@"Aanmelden", YES); [_afrond addTarget:self action:@selector(afronden) forControlEvents:UIControlEventTouchUpInside];
  for (UILabel *l in @[_titel, _uitleg, _adres, _status, _zelf]) l.textAlignment = NSTextAlignmentCenter;
  for (UIView *v in @[_titel, _uitleg, _qr, _adres, _status, _zelf, _id, _url, _kopieer, _afrond]) [_rol addSubview:v];
  NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
  [n addObserver:self selector:@selector(toetsenbord:) name:UIKeyboardWillChangeFrameNotification object:nil];
  [n addObserver:self selector:@selector(startServer) name:UIApplicationDidBecomeActiveNotification object:nil];
  [n addObserver:self selector:@selector(stopServer) name:UIApplicationDidEnterBackgroundNotification object:nil];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; [_server stop]; }
- (UITextField *)veld:(NSString *)hint {
  UITextField *f = [UITextField new];
  f.backgroundColor = KleurVlak(); f.textColor = KleurTekst(); f.font = Letter(16); f.layer.cornerRadius = 8;
  f.attributedPlaceholder = [[NSAttributedString alloc] initWithString:hint attributes:@{NSForegroundColorAttributeName:KleurGrijs()}];
  f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)]; f.leftViewMode = UITextFieldViewModeAlways;
  f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.autocorrectionType = UITextAutocorrectionTypeNo;
  f.clearButtonMode = UITextFieldViewModeWhileEditing; f.returnKeyType = UIReturnKeyDone; f.delegate = self;
  return f;
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [f resignFirstResponder]; return YES; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [UIApplication sharedApplication].idleTimerDisabled = YES; [self startServer]; }
- (void)viewWillDisappear:(BOOL)a { [super viewWillDisappear:a]; [UIApplication sharedApplication].idleTimerDisabled = NO; [self stopServer]; }
- (void)stopServer { [_server stop]; _server = nil; }
- (void)startServer {
  [self stopServer];
  NSString *ip = [Server wifiAdres];
  __weak Aanmelden *ik = self;
  _server = [Server new];
  BOOL ok = ip && [_server start:8888 verzoek:^(NSString *pad, NSDictionary *velden, void (^antwoord)(NSString *, NSString *)) {
    [ik verzoek:pad velden:velden antwoord:antwoord];
  }];
  if (ok) {
    NSString *u = [NSString stringWithFormat:@"http://%@:8888", ip];
    _adres.text = u; _qr.image = [self qrVan:u];
  } else {
    _adres.text = ip ? @"Webpagina kon niet starten" : @"Geen wifi";
    _qr.image = nil;
    _status.text = @"Verbind de iPad met wifi en open de app opnieuw, of gebruik de velden hieronder.";
  }
  [self.view setNeedsLayout];
}
- (UIImage *)qrVan:(NSString *)t {
  CIFilter *f = [CIFilter filterWithName:@"CIQRCodeGenerator"];
  [f setValue:[t dataUsingEncoding:NSISOLatin1StringEncoding] forKey:@"inputMessage"];
  CIImage *i = f.outputImage; if (!i) return nil;
  CGImageRef c = [[CIContext contextWithOptions:nil] createCGImage:i fromRect:i.extent];
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(220, 220), YES, 1);
  [[UIColor whiteColor] setFill]; UIRectFill(CGRectMake(0, 0, 220, 220));
  CGContextRef x = UIGraphicsGetCurrentContext();
  CGContextSetInterpolationQuality(x, kCGInterpolationNone);
  CGContextDrawImage(x, CGRectMake(12, 12, 196, 196), c);
  UIImage *r = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext(); CGImageRelease(c);
  return r;
}
- (void)verzoek:(NSString *)pad velden:(NSDictionary *)v antwoord:(void (^)(NSString *, NSString *))antwoord {
  if ([pad isEqual:@"/start"]) {
    NSString *i = Schoon(v[@"id"]);
    if (!GeldigeId(i)) return antwoord(Pagina(@"Dat is geen Client ID: hij telt 32 cijfers en letters a tot f.", NO), nil);
    [self zetId:i];
    [self toonStatus:@"Aanmelden bezig op je andere toestel…"];
    return antwoord(nil, [[Spotify deel] aanmeldURL].absoluteString);
  }
  if ([pad isEqual:@"/klaar"]) {
    if (![Spotify deel].clientId) return antwoord(Pagina(@"Doe eerst stap 2.", NO), nil);
    [self toonStatus:@"Controleren…"];
    [[Spotify deel] rondAf:v[@"url"] ?: @"" klaar:^(NSString *fout) {
      [self toonStatus:fout ?: @"Gelukt! Je bent aangemeld."];
      antwoord(Pagina(fout ?: @"Gelukt! Je kunt nu verder op de iPad.", !fout), nil);
    }];
    return;
  }
  antwoord(Pagina(nil, NO), nil);
}
- (void)toonStatus:(NSString *)t { _status.text = t; [self.view setNeedsLayout]; }
- (void)zetId:(NSString *)i {
  if (![i isEqual:[Spotify deel].clientId]) { // andere Client ID: nieuwe poging
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"pkce"];
    [Spotify deel].clientId = i;
  }
  _id.text = i;
}
- (void)kopieer {
  NSString *i = Schoon(_id.text);
  if (!GeldigeId(i)) { [self toonStatus:@"Vul eerst een geldige Client ID in (32 tekens)."]; return; }
  [self zetId:i];
  [UIPasteboard generalPasteboard].string = [[Spotify deel] aanmeldURL].absoluteString;
  Melding(@"Link gekopieerd");
}
- (void)afronden {
  [self.view endEditing:YES];
  NSString *i = Schoon(_id.text);
  if (!GeldigeId(i)) { [self toonStatus:@"Vul eerst een geldige Client ID in (32 tekens)."]; return; }
  [self zetId:i];
  [self toonStatus:@"Controleren…"]; _afrond.enabled = NO;
  [[Spotify deel] rondAf:_url.text ?: @"" klaar:^(NSString *fout) {
    self->_afrond.enabled = YES;
    [self toonStatus:fout ?: @"Gelukt! Je bent aangemeld."];
  }];
}
- (void)toetsenbord:(NSNotification *)n {
  CGRect r = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
  _toetsen = MAX(0, self.view.bounds.size.height - r.origin.y);
  [self.view setNeedsLayout];
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
  _rol.frame = CGRectMake(0, 20, W, H - 20 - _toetsen);
  CGFloat b = 600, x = (W - b) / 2, y = 20;
  _titel.frame = CGRectMake(x, y, b, 44); y += 50;
  _uitleg.frame = CGRectMake(x, y, b, 74); y += 82;
  _qr.frame = CGRectMake((W - 220) / 2, y, 220, _qr.image ? 220 : 0); y += _qr.frame.size.height + 6;
  _adres.frame = CGRectMake(x, y, b, 36); y += 40;
  CGFloat sh = _status.text.length ? [_status sizeThatFits:CGSizeMake(b, 200)].height + 8 : 0;
  _status.frame = CGRectMake(x, y, b, sh); y += sh + 8;
  _zelf.frame = CGRectMake(x, y, b, 40); y += 48;
  _id.frame = CGRectMake(x, y, b - 220, 44); _kopieer.frame = CGRectMake(x + b - 208, y, 208, 44); y += 56;
  _url.frame = CGRectMake(x, y, b - 220, 44); _afrond.frame = CGRectMake(x + b - 208, y, 208, 44); y += 68;
  _rol.contentSize = CGSizeMake(W, y);
}
@end
