#import "Speler.h"
#import "Spotify.h"
#import "Thema.h"
#import "Apparaten.h"
#import "Lijst.h"

// Knoppen, voortgang en teksten die de balk en het grote scherm delen
@interface Bediening : NSObject
@property (nonatomic, strong) Plaatje *hoes;
@property (nonatomic, strong) UILabel *naam, *artiest, *nu, *totaal, *apparaatNaam;
@property (nonatomic, strong) UIButton *speel, *vorige, *volgende, *hart, *apparaat;
@property (nonatomic, strong) UISlider *schuif;
@property (nonatomic) BOOL sleept, groot;
@end
@implementation Bediening
- (instancetype)initIn:(UIView *)v groot:(BOOL)groot {
  if ((self = [super init])) {
    Spotify *s = [Spotify deel];
    _groot = groot;
    _hoes = [Plaatje new];
    _naam = Label(Vet(groot ? 24 : 15), KleurTekst()); _artiest = Label(Letter(groot ? 17 : 13), KleurGrijs());
    _nu = Label(Letter(12), KleurGrijs()); _totaal = Label(Letter(12), KleurGrijs()); _nu.textAlignment = NSTextAlignmentRight;
    _apparaatNaam = Label(Letter(12), KleurAccent()); _apparaatNaam.textAlignment = NSTextAlignmentCenter;
    _vorige = Knop(@"vorige", groot ? 34 : 22, s, @selector(vorige));
    _volgende = Knop(@"volgende", groot ? 34 : 22, s, @selector(volgende));
    _speel = Knop(@"speel", groot ? 34 : 22, s, @selector(speelPauze));
    _speel.backgroundColor = KleurTekst(); _speel.tintColor = KleurPaneel();
    _hart = Knop(@"hart", 26, s, @selector(wisselFavoriet));
    _apparaat = Knop(@"apparaat", 24, self, @selector(kiesApparaat));
    _schuif = [UISlider new];
    _schuif.minimumTrackTintColor = KleurAccent(); _schuif.maximumTrackTintColor = [UIColor colorWithWhite:0.35 alpha:1];
    [_schuif addTarget:self action:@selector(sleep) forControlEvents:UIControlEventValueChanged];
    [_schuif addTarget:self action:@selector(los) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [_schuif addTarget:self action:@selector(afgebroken) forControlEvents:UIControlEventTouchCancel];
    for (UIView *x in @[_hoes, _naam, _artiest, _nu, _totaal, _apparaatNaam, _vorige, _speel, _volgende, _hart, _apparaat, _schuif]) [v addSubview:x];
    NSNotificationCenter *n = [NSNotificationCenter defaultCenter];
    [n addObserver:self selector:@selector(toon) name:SpotifySpelerVeranderd object:nil];
    [n addObserver:self selector:@selector(tik) name:SpotifyTik object:nil];
  }
  return self;
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)kiesApparaat { [Apparaten toon:nil]; }
- (void)sleep { _sleept = YES; _nu.text = Tijd((long long)(_schuif.value * [Spotify deel].duur)); }
- (void)los { _sleept = NO; if ([Spotify deel].duur) [[Spotify deel] spring:(long long)(_schuif.value * [Spotify deel].duur)]; }
- (void)afgebroken { _sleept = NO; }
- (void)tik {
  if (_sleept) return;
  Spotify *s = [Spotify deel];
  _schuif.value = s.duur ? (float)s.positie / s.duur : 0;
  _nu.text = Tijd(s.positie); _totaal.text = Tijd(s.duur);
}
- (void)toon {
  Spotify *s = [Spotify deel];
  NSDictionary *d = s.nummer;
  _naam.text = d ? Tekst(d, @"name") : @"Niets aan het spelen";
  _artiest.text = d ? Namen(d) : @"Kies een nummer";
  [_hoes laad:Hoes(Reeks(d, @"album.images") ?: Reeks(d, @"images"), _groot ? 500 : 64)];
  [_speel setImage:Teken(s.speelt ? @"pauze" : @"speel", _groot ? 34 : 22) forState:UIControlStateNormal];
  [_hart setImage:Teken(s.favoriet ? @"hartvol" : @"hart", 26) forState:UIControlStateNormal];
  _hart.tintColor = s.favoriet ? KleurAccent() : KleurGrijs();
  _hart.enabled = d != nil; _schuif.enabled = d != nil;
  _apparaatNaam.text = Tekst(s.apparaat, @"name") ?: @"Kies apparaat";
  [self tik];
}
@end

@implementation Speelbalk { Bediening *_b; UIButton *_open; }
- (instancetype)initWithFrame:(CGRect)f {
  if ((self = [super initWithFrame:f])) {
    self.backgroundColor = KleurVlak();
    _b = [[Bediening alloc] initIn:self groot:NO];
    // Onzichtbare knop over hoes en titel opent het grote scherm
    _open = [UIButton buttonWithType:UIButtonTypeCustom];
    [_open addTarget:self action:@selector(groot) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_open];
  }
  return self;
}
- (void)groot {
  [Bovenste() presentViewController:[GrootScherm new] animated:YES completion:nil];
}
- (void)layoutSubviews {
  [super layoutSubviews];
  CGFloat W = self.bounds.size.width;
  CGFloat links = W > 800 ? 300 : 240, rechts = W > 800 ? 220 : 170, m = W - links - rechts;
  _b.hoes.frame = CGRectMake(13, 13, 64, 64);
  _b.naam.frame = CGRectMake(89, 24, links - 95, 21);
  _b.artiest.frame = CGRectMake(89, 47, links - 95, 18);
  _open.frame = CGRectMake(0, 0, links, 90);
  CGFloat cx = links + m / 2;
  _b.speel.frame = CGRectMake(cx - 22, 6, 44, 44); _b.speel.layer.cornerRadius = 22;
  _b.vorige.frame = CGRectMake(cx - 86, 6, 48, 44);
  _b.volgende.frame = CGRectMake(cx + 38, 6, 48, 44);
  _b.nu.frame = CGRectMake(links, 60, 44, 18);
  _b.schuif.frame = CGRectMake(links + 52, 52, m - 104, 34);
  _b.totaal.frame = CGRectMake(links + m - 44, 60, 44, 18);
  _b.hart.frame = CGRectMake(W - rechts + 6, 20, 48, 48);
  _b.apparaat.frame = CGRectMake(W - rechts + 58 + (rechts - 62) / 2 - 24, 12, 48, 44);
  _b.apparaatNaam.frame = CGRectMake(W - rechts + 58, 60, rechts - 62, 18);
  [_b toon];
}
@end

@implementation GrootScherm {
  Bediening *_b;
  UIButton *_dicht, *_shuffle, *_herhaal, *_wachtrij;
  UIImageView *_luid;
  UISlider *_volume;
  BOOL _volumeSleept;
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = KleurAchter();
  _b = [[Bediening alloc] initIn:self.view groot:YES];
  _b.naam.textAlignment = _b.artiest.textAlignment = NSTextAlignmentCenter;
  _dicht = Knop(@"omlaag", 30, self, @selector(sluit));
  _shuffle = Knop(@"shuffle", 26, self, @selector(wisselShuffle));
  _herhaal = Knop(@"herhaal", 26, [Spotify deel], @selector(wisselHerhaal));
  _wachtrij = Knop(@"rij", 26, self, @selector(toonWachtrij));
  _luid = [[UIImageView alloc] initWithImage:Teken(@"volume", 22)]; _luid.tintColor = KleurGrijs();
  _volume = [UISlider new];
  _volume.minimumTrackTintColor = KleurTekst(); _volume.maximumTrackTintColor = [UIColor colorWithWhite:0.35 alpha:1];
  _volume.maximumValue = 100;
  [_volume addTarget:self action:@selector(volumeSleep) forControlEvents:UIControlEventTouchDown];
  [_volume addTarget:self action:@selector(volumeLos) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
  [_volume addTarget:self action:@selector(volumeAf) forControlEvents:UIControlEventTouchCancel];
  for (UIView *v in @[_dicht, _shuffle, _herhaal, _wachtrij, _luid, _volume]) [self.view addSubview:v];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(toon) name:SpotifySpelerVeranderd object:nil];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)sluit { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)wisselShuffle { [[Spotify deel] zetShuffle:![Spotify deel].shuffle daarna:nil]; }
- (void)volumeSleep { _volumeSleept = YES; }
- (void)volumeAf { _volumeSleept = NO; }
- (void)volumeLos { _volumeSleept = NO; [[Spotify deel] zetVolume:(int)_volume.value]; }
- (void)toonWachtrij {
  UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:[Lijst wachtrij]];
  n.modalPresentationStyle = UIModalPresentationFormSheet;
  [self presentViewController:n animated:YES completion:nil];
}
- (void)toon {
  Spotify *s = [Spotify deel];
  _shuffle.tintColor = s.shuffle ? KleurAccent() : KleurGrijs();
  _herhaal.tintColor = [s.herhaal isEqual:@"off"] ? KleurGrijs() : KleurAccent();
  [_herhaal setImage:Teken([s.herhaal isEqual:@"track"] ? @"herhaal1" : @"herhaal", 26) forState:UIControlStateNormal];
  id v = Waarde(s.apparaat, @"volume_percent");
  _volume.enabled = v && ![Waarde(s.apparaat, @"supports_volume") isEqual:@NO];
  if (!_volumeSleept) _volume.value = [v floatValue];
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
  _dicht.frame = CGRectMake(12, 24, 56, 48);
  CGRect hoes; CGFloat x, b, y;
  if (W > H) { // liggend: hoes links, bediening rechts
    hoes = CGRectMake(56, (H - 440) / 2 + 20, 440, 440);
    x = 544; b = W - x - 40; y = hoes.origin.y + 30;
  } else {
    hoes = CGRectMake((W - 520) / 2, 80, 520, 520);
    x = (W - 600) / 2; b = 600; y = 624;
  }
  _b.hoes.frame = hoes;
  _b.naam.frame = CGRectMake(x, y, b, 34); y += 38;
  _b.artiest.frame = CGRectMake(x, y, b, 24); y += 40;
  _b.schuif.frame = CGRectMake(x + 54, y, b - 108, 34);
  _b.nu.frame = CGRectMake(x, y + 8, 48, 18); _b.totaal.frame = CGRectMake(x + b - 48, y + 8, 48, 18); y += 52;
  CGFloat cx = x + b / 2;
  _b.speel.frame = CGRectMake(cx - 36, y, 72, 72); _b.speel.layer.cornerRadius = 36;
  _b.vorige.frame = CGRectMake(cx - 120, y + 8, 56, 56); _b.volgende.frame = CGRectMake(cx + 64, y + 8, 56, 56);
  _shuffle.frame = CGRectMake(x, y + 12, 48, 48); _herhaal.frame = CGRectMake(x + b - 48, y + 12, 48, 48); y += 92;
  _luid.frame = CGRectMake(x + 40, y + 6, 22, 22); _volume.frame = CGRectMake(x + 76, y, b - 116, 34); y += 52;
  _b.hart.frame = CGRectMake(x + 16, y, 48, 48);
  _b.apparaat.frame = CGRectMake(cx - 24, y, 48, 44); _b.apparaatNaam.frame = CGRectMake(cx - 100, y + 44, 200, 18);
  _wachtrij.frame = CGRectMake(x + b - 64, y, 48, 48);
  [_b toon]; [self toon];
}
@end
