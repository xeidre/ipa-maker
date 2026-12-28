#import "Lijst.h"
#import "Spotify.h"
#import "Thema.h"

@interface Sectie : NSObject
@property (nonatomic, copy) NSString *titel, *pad, *sleutel, *volgende, *leeg;
@property (nonatomic, strong) NSMutableArray *dingen;
@property (nonatomic) BOOL bezig, vanzelf, uniek;
@end
@implementation Sectie
@end
static Sectie *S(NSString *titel, NSString *pad, NSString *sleutel) {
  Sectie *s = [Sectie new]; s.titel = titel; s.pad = pad; s.sleutel = sleutel; s.dingen = [NSMutableArray array]; return s;
}
// Haalt uit een omhulsel (bewaard nummer, album, regel van een lijst) het eigenlijke ding
static NSDictionary *Uitpakken(id x) {
  if (![x isKindOfClass:[NSDictionary class]]) return nil;
  if (Tekst(x, @"type")) return x;
  for (NSString *k in @[@"item", @"track", @"album", @"episode"])
    if ([Waarde(x, k) isKindOfClass:[NSDictionary class]]) return Waarde(x, k);
  return nil;
}

@interface Cel : UITableViewCell
@property (nonatomic, strong) Plaatje *hoes;
@property (nonatomic, strong) UILabel *naam, *sub, *tijd;
@property (nonatomic, strong) UIButton *meer;
@property (nonatomic, copy) void (^tik)(UIView *);
@end
@implementation Cel
- (instancetype)initWithStyle:(UITableViewCellStyle)st reuseIdentifier:(NSString *)r {
  if ((self = [super initWithStyle:st reuseIdentifier:r])) {
    self.backgroundColor = KleurAchter();
    UIView *v = [UIView new]; v.backgroundColor = KleurVlak(); self.selectedBackgroundView = v;
    _hoes = [Plaatje new]; _naam = Label(Vet(16), KleurTekst()); _sub = Label(Letter(13), KleurGrijs()); _tijd = Label(Letter(13), KleurGrijs());
    _tijd.textAlignment = NSTextAlignmentRight;
    _meer = Knop(@"meer", 22, self, @selector(drukMeer)); _meer.tintColor = KleurGrijs();
    for (UIView *x in @[_hoes, _naam, _sub, _tijd, _meer]) [self.contentView addSubview:x];
  }
  return self;
}
- (void)drukMeer { if (_tik) _tik(_meer); }
- (void)layoutSubviews {
  [super layoutSubviews];
  CGFloat W = self.contentView.bounds.size.width;
  _hoes.frame = CGRectMake(16, 8, 48, 48);
  CGFloat rechts = W - 8;
  if (!_meer.hidden) { _meer.frame = CGRectMake(rechts - 48, 10, 48, 44); rechts -= 52; }
  if (_tijd.text.length) { _tijd.frame = CGRectMake(rechts - 60, 22, 56, 20); rechts -= 66; }
  _naam.frame = CGRectMake(76, 11, rechts - 80, 22);
  _sub.frame = CGRectMake(76, 34, rechts - 80, 19);
}
@end

@interface Lijst () <UISearchBarDelegate>
@end
@implementation Lijst {
  NSString *_soort, *_melding;
  NSDictionary *_ding;
  NSArray *_secties;
  UISearchBar *_zoek;
  UIButton *_bewaar;
  BOOL _bewaard;
  int _versie;
}
+ (Lijst *)maak:(NSString *)soort titel:(NSString *)titel secties:(NSArray *)secties {
  Lijst *l = [[Lijst alloc] initWithStyle:UITableViewStylePlain];
  l->_soort = soort; l.title = titel; l->_secties = secties;
  return l;
}
+ (Lijst *)start {
  Sectie *r = S(@"Onlangs gespeeld", @"/me/player/recently-played?limit=20", nil); r.uniek = YES;
  Sectie *n = S(@"Jouw topnummers", @"/me/top/tracks?limit=10&time_range=short_term", nil);
  Sectie *a = S(@"Jouw topartiesten", @"/me/top/artists?limit=10", nil);
  return [self maak:@"start" titel:@"Start" secties:@[r, n, a]];
}
+ (Lijst *)zoeken { return [self maak:@"zoeken" titel:@"Zoeken" secties:@[]]; }
+ (Lijst *)bieb:(NSString *)soort titel:(NSString *)t pad:(NSString *)pad sleutel:(NSString *)k leeg:(NSString *)leeg {
  Sectie *s = S(nil, pad, k); s.vanzelf = YES; s.leeg = leeg;
  return [self maak:soort titel:t secties:@[s]];
}
+ (Lijst *)afspeellijsten { return [self bieb:@"lijsten" titel:@"Afspeellijsten" pad:@"/me/playlists?limit=50" sleutel:nil leeg:@"Nog geen afspeellijsten. Tik op Nieuw om er een te maken."]; }
+ (Lijst *)favorieten { return [self bieb:@"favorieten" titel:@"Favoriete nummers" pad:@"/me/tracks?limit=50" sleutel:nil leeg:@"Nog geen favorieten. Tik op het hartje bij een nummer."]; }
+ (Lijst *)albums { return [self bieb:@"albums" titel:@"Albums" pad:@"/me/albums?limit=50" sleutel:nil leeg:@"Nog geen bewaarde albums."]; }
+ (Lijst *)artiesten { return [self bieb:@"artiesten" titel:@"Artiesten" pad:@"/me/following?type=artist&limit=50" sleutel:@"artists" leeg:@"Je volgt nog geen artiesten."]; }
+ (Lijst *)wachtrij {
  Sectie *n = S(@"Speelt nu", @"/me/player/queue", @"currently_playing");
  Sectie *q = S(@"Hierna", @"/me/player/queue", @"queue"); q.leeg = @"De wachtrij is leeg.";
  return [self maak:@"wachtrij" titel:@"Wachtrij" secties:@[n, q]];
}
+ (Lijst *)detail:(NSDictionary *)d {
  NSString *t = Tekst(d, @"type"), *i = Tekst(d, @"id");
  NSArray *s;
  if ([t isEqual:@"album"]) s = @[S(nil, [NSString stringWithFormat:@"/albums/%@/tracks?limit=50", i], nil)];
  else if ([t isEqual:@"playlist"]) s = @[S(nil, [NSString stringWithFormat:@"/playlists/%@/items?limit=50&additional_types=track,episode", i], nil)];
  else {
    NSString *q = [NSString stringWithFormat:@"artist:\"%@\"", Tekst(d, @"name") ?: @""];
    s = @[S(@"Nummers", [NSString stringWithFormat:@"/search?type=track&limit=10&q=%@", Codeer(q)], @"tracks"),
          S(@"Albums", [NSString stringWithFormat:@"/artists/%@/albums?include_groups=album&limit=10", i], nil),
          S(@"Singles en ep's", [NSString stringWithFormat:@"/artists/%@/albums?include_groups=single&limit=10", i], nil)];
  }
  if (![t isEqual:@"artist"]) { [(Sectie *)s[0] setVanzelf:YES]; [(Sectie *)s[0] setLeeg:@"Hier staan nog geen nummers."]; }
  Lijst *l = [self maak:t titel:Tekst(d, @"name") secties:s];
  l->_ding = d;
  return l;
}

- (void)viewDidLoad {
  [super viewDidLoad];
  self.tableView.backgroundColor = KleurAchter();
  self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
  self.tableView.rowHeight = 64;
  self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
  self.tableView.tableFooterView = [UIView new];
  if ([_soort isEqual:@"zoeken"]) {
    _zoek = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 500, 56)];
    _zoek.placeholder = @"Nummers, artiesten, albums, lijsten";
    _zoek.delegate = self; _zoek.barTintColor = KleurAchter();
    self.tableView.tableHeaderView = _zoek;
    _melding = @"Waar heb je zin in?";
  } else {
    UIRefreshControl *r = [UIRefreshControl new]; r.tintColor = KleurGrijs();
    [r addTarget:self action:@selector(laadAlles) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = r;
    if (_ding) [self maakKop];
    if ([_soort isEqual:@"lijsten"]) self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Nieuw" style:UIBarButtonItemStylePlain target:self action:@selector(nieuweLijst)];
    if ([_soort isEqual:@"wachtrij"]) {
      self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Sluit" style:UIBarButtonItemStylePlain target:self action:@selector(sluit)];
      [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(nummerAnders) name:SpotifySpelerVeranderd object:nil];
    }
    [self laadAlles];
  }
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidAppear:(BOOL)a {
  [super viewDidAppear:a];
  if (_zoek && !_secties.count) [_zoek becomeFirstResponder];
  [self.tableView reloadData]; // markering van het huidige nummer bijwerken
}
- (void)sluit { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)nummerAnders {
  Sectie *n = _secties[0];
  NSString *nu = Tekst([Spotify deel].nummer, @"uri");
  if (!n.bezig && n.dingen.count && nu && ![nu isEqual:Tekst(n.dingen[0], @"uri")]) [self laadAlles];
}

#pragma mark Kop van album, afspeellijst, artiest
- (void)maakKop {
  UIView *k = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 548, 184)];
  Plaatje *p = [[Plaatje alloc] initWithFrame:CGRectMake(16, 16, 152, 152)];
  [p laad:Hoes(Reeks(_ding, @"images"), 150)];
  if ([_soort isEqual:@"artist"]) p.layer.cornerRadius = 76;
  UILabel *n = Label(Vet(24), KleurTekst()); n.frame = CGRectMake(184, 16, 348, 62); n.numberOfLines = 2; n.text = Tekst(_ding, @"name");
  UILabel *s = Label(Letter(14), KleurGrijs()); s.frame = CGRectMake(184, 80, 348, 22);
  s.text = [_soort isEqual:@"album"] ? [NSString stringWithFormat:@"%@ · %@", Namen(_ding), [(Tekst(_ding, @"release_date") ?: @"") componentsSeparatedByString:@"-"][0]]
         : [_soort isEqual:@"playlist"] ? [NSString stringWithFormat:@"Afspeellijst van %@", Tekst(_ding, @"owner.display_name") ?: @"Spotify"] : @"Artiest";
  n.autoresizingMask = s.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  UIButton *speel = Pil(@"Afspelen", YES); speel.frame = CGRectMake(184, 120, 120, 44);
  [speel addTarget:self action:@selector(speelAlles) forControlEvents:UIControlEventTouchUpInside];
  UIButton *meng = Pil(@"Shuffle", NO); meng.frame = CGRectMake(312, 120, 100, 44);
  [meng addTarget:self action:@selector(shuffleAlles) forControlEvents:UIControlEventTouchUpInside];
  for (UIView *v in @[p, n, s, speel, meng]) [k addSubview:v];
  // Je eigen afspeellijst hoef je niet te bewaren
  if (!([_soort isEqual:@"playlist"] && [Tekst(_ding, @"owner.id") isEqual:[Spotify deel].mijnId])) {
    _bewaar = Pil(@"…", NO); _bewaar.frame = CGRectMake(420, 120, 116, 44); _bewaar.enabled = NO;
    [_bewaar addTarget:self action:@selector(wisselBewaard) forControlEvents:UIControlEventTouchUpInside];
    [k addSubview:_bewaar];
    __weak Lijst *ik = self;
    [[Spotify deel] bevat:Tekst(_ding, @"uri") klaar:^(BOOL ja) { [ik zetBewaard:ja]; }];
  }
  self.tableView.tableHeaderView = k;
}
- (void)zetBewaard:(BOOL)ja {
  _bewaard = ja; _bewaar.enabled = YES;
  BOOL artiest = [_soort isEqual:@"artist"];
  [_bewaar setTitle:ja ? (artiest ? @"Volgend ✓" : @"Bewaard ✓") : (artiest ? @"Volgen" : @"Bewaren") forState:UIControlStateNormal];
}
- (void)wisselBewaard {
  BOOL nieuw = !_bewaard; _bewaar.enabled = NO;
  [[Spotify deel] bibliotheek:nieuw uri:Tekst(_ding, @"uri") klaar:^(BOOL ok) { [self zetBewaard:ok ? nieuw : !nieuw]; }];
}
- (void)speelAlles { [[Spotify deel] speel:@{@"context_uri":Tekst(_ding, @"uri") ?: @""}]; }
- (void)shuffleAlles {
  [[Spotify deel] zetShuffle:YES daarna:^{ [self speelAlles]; }];
}

#pragma mark Laden
- (void)laadAlles {
  _versie++; _melding = nil;
  if ([_soort isEqual:@"zoeken"]) return;
  for (Sectie *s in _secties) [self laad:s pad:s.pad meer:NO];
}
- (void)laad:(Sectie *)s pad:(NSString *)pad meer:(BOOL)meer {
  s.bezig = YES;
  int v = _versie;
  [[Spotify deel] haal:pad klaar:^(id j, NSString *fout, NSInteger status, BOOL oud) {
    if (v != self->_versie) return;
    s.bezig = NO;
    [self.refreshControl endRefreshing];
    if (!meer) [s.dingen removeAllObjects];
    s.volgende = nil;
    if (j) [self verwerk:j in:s];
    if (fout) {
      s.volgende = nil;
      if (status == 403 && [self->_soort isEqual:@"playlist"]) self->_melding = @"Spotify geeft apps de nummers van andermans afspeellijsten niet. Met Afspelen hierboven kun je ze wel beluisteren.";
      else if (status == 404 && [self->_soort isEqual:@"playlist"]) self->_melding = @"Deze lijst van Spotify zelf is niet te bekijken. Probeer Afspelen.";
      else self->_melding = oud ? [fout stringByAppendingString:@" – je ziet de laatst bewaarde gegevens."] : [fout stringByAppendingString:@" – trek omlaag om opnieuw te proberen."];
    }
    [self.tableView reloadData];
  }];
  [self.tableView reloadData];
}
- (void)verwerk:(id)j in:(Sectie *)s {
  id blad = s.sleutel ? Waarde(j, s.sleutel) : j;
  NSArray *a;
  if ([blad isKindOfClass:[NSArray class]]) a = blad;
  else if (Tekst(blad, @"type")) a = @[blad];
  else a = Reeks(blad, @"items");
  for (id x in a) {
    NSDictionary *d = Uitpakken(x);
    if (!d) continue;
    if (s.uniek && [[s.dingen valueForKey:@"uri"] containsObject:Tekst(d, @"uri") ?: @""]) continue;
    // Nummers van een album hebben zelf geen albumgegevens
    if ([_soort isEqual:@"album"] && !Waarde(d, @"album")) { NSMutableDictionary *m = [d mutableCopy]; m[@"album"] = _ding; d = m; }
    [s.dingen addObject:d];
  }
  s.volgende = [_soort isEqual:@"start"] ? nil : Tekst(blad, @"next");
}
- (void)searchBar:(UISearchBar *)b textDidChange:(NSString *)t {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(zoek) object:nil];
  [self performSelector:@selector(zoek) withObject:nil afterDelay:0.7];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)b {
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(zoek) object:nil];
  [b resignFirstResponder]; [self zoek];
}
- (void)zoek {
  NSString *q = [_zoek.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
  int v = ++_versie;
  if (!q.length) { _secties = @[]; _melding = @"Waar heb je zin in?"; [self.tableView reloadData]; return; }
  _melding = @"Zoeken…"; [self.tableView reloadData];
  NSString *pad = [NSString stringWithFormat:@"/search?type=track,artist,album,playlist&limit=10&q=%@", Codeer(q)];
  [[Spotify deel] api:@"GET" pad:pad body:nil klaar:^(id j, NSString *fout, NSInteger status) {
    if (v != self->_versie) return;
    NSMutableArray *alles = [NSMutableArray array];
    NSArray *k = @[@"tracks", @"artists", @"albums", @"playlists"], *n = @[@"Nummers", @"Artiesten", @"Albums", @"Afspeellijsten"];
    for (int i = 0; i < 4; i++) {
      Sectie *s = S(n[i], pad, k[i]);
      [self verwerk:j in:s];
      if (s.dingen.count) [alles addObject:s];
    }
    self->_secties = alles;
    self->_melding = fout ?: (alles.count ? nil : @"Niets gevonden.");
    [self.tableView reloadData];
  }];
}

#pragma mark Tabel
// Na alle secties volgt een lege sectie die de melding onderaan draagt
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _secties.count + 1; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)n {
  if (n == (NSInteger)_secties.count) return 0;
  Sectie *s = _secties[n];
  return s.dingen.count + (s.volgende || (s.bezig && !s.dingen.count) ? 1 : 0);
}
- (NSString *)onderschrift:(NSInteger)n {
  if (n < (NSInteger)_secties.count) {
    Sectie *s = _secties[n];
    return !s.bezig && !s.dingen.count && !_melding ? s.leeg : nil;
  }
  return _melding;
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)n {
  if (n == (NSInteger)_secties.count) return 0.01;
  Sectie *s = _secties[n];
  return s.titel && (s.dingen.count || s.leeg) ? 48 : 0.01;
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)n {
  if ([self tableView:t heightForHeaderInSection:n] < 1) return nil;
  UIView *v = [UIView new]; v.backgroundColor = KleurAchter();
  UILabel *l = Label(Vet(20), KleurTekst()); l.text = [(Sectie *)_secties[n] titel]; l.frame = CGRectMake(16, 10, 400, 32);
  [v addSubview:l];
  return v;
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)n { return [self onderschrift:n].length ? 88 : 0.01; }
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)n {
  NSString *m = [self onderschrift:n]; if (!m.length) return nil;
  UILabel *l = Label(Letter(15), KleurGrijs()); l.numberOfLines = 0; l.textAlignment = NSTextAlignmentCenter; l.text = m;
  l.frame = CGRectMake(20, 0, t.bounds.size.width - 40, 88); l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, t.bounds.size.width, 88)];
  [v addSubview:l];
  return v;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  Sectie *s = _secties[ip.section];
  if (ip.row >= (NSInteger)s.dingen.count) {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.backgroundColor = KleurAchter(); c.selectionStyle = UITableViewCellSelectionStyleNone;
    c.textLabel.textAlignment = NSTextAlignmentCenter; c.textLabel.textColor = KleurAccent(); c.textLabel.font = Vet(15);
    c.textLabel.text = s.bezig ? @"Laden…" : @"Meer laden";
    return c;
  }
  Cel *c = [t dequeueReusableCellWithIdentifier:@"c"] ?: [[Cel alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
  NSDictionary *d = s.dingen[ip.row];
  NSString *soort = Tekst(d, @"type");
  BOOL nummer = [soort isEqual:@"track"] || [soort isEqual:@"episode"];
  c.naam.text = Tekst(d, @"name");
  c.sub.text = nummer || [soort isEqual:@"album"] ? Namen(d) : [soort isEqual:@"artist"] ? @"Artiest"
    : [NSString stringWithFormat:@"Afspeellijst · %@", Tekst(d, @"owner.display_name") ?: @"Spotify"];
  [c.hoes laad:Hoes(Reeks(d, @"album.images") ?: Reeks(d, @"images"), 48)];
  c.hoes.layer.cornerRadius = [soort isEqual:@"artist"] ? 24 : 2;
  c.tijd.text = nummer ? Tijd([Waarde(d, @"duration_ms") longLongValue]) : @"";
  c.meer.hidden = !nummer;
  BOOL nu = [Tekst(d, @"uri") isEqual:Tekst([Spotify deel].nummer, @"uri")];
  c.naam.textColor = nu ? KleurAccent() : KleurTekst();
  __weak Lijst *ik = self;
  c.tik = ^(UIView *van) { [ik menu:d sectie:s van:van]; };
  [c setNeedsLayout];
  return c;
}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)c forRowAtIndexPath:(NSIndexPath *)ip {
  Sectie *s = _secties[ip.section];
  if (s.vanzelf && s.volgende && !s.bezig && ip.row == (NSInteger)s.dingen.count)
    dispatch_async(dispatch_get_main_queue(), ^{ if (!s.bezig && s.volgende) [self laad:s pad:s.volgende meer:YES]; });
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  [_zoek resignFirstResponder];
  Sectie *s = _secties[ip.section];
  if (ip.row >= (NSInteger)s.dingen.count) { if (!s.bezig && s.volgende) [self laad:s pad:s.volgende meer:YES]; return; }
  NSDictionary *d = s.dingen[ip.row];
  NSString *soort = Tekst(d, @"type"), *uri = Tekst(d, @"uri");
  if (![soort isEqual:@"track"] && ![soort isEqual:@"episode"]) { [self.navigationController pushViewController:[Lijst detail:d] animated:YES]; return; }
  if (!uri) return;
  if ([Waarde(d, @"is_local") boolValue]) { Melding(@"Eigen bestanden kunnen niet op afstand gestart worden."); return; }
  if ([_soort isEqual:@"album"] || [_soort isEqual:@"playlist"]) {
    [[Spotify deel] speel:@{@"context_uri":Tekst(_ding, @"uri") ?: @"", @"offset":@{@"uri":uri}}];
  } else { // losse lijst: speel vanaf dit nummer de volgende mee
    NSMutableArray *u = [NSMutableArray array];
    for (NSUInteger i = ip.row; i < s.dingen.count && u.count < 50; i++)
      if (Tekst(s.dingen[i], @"uri") && ![Waarde(s.dingen[i], @"is_local") boolValue]) [u addObject:Tekst(s.dingen[i], @"uri")];
    [[Spotify deel] speel:@{@"uris":u}];
  }
  [self performSelector:@selector(herlaad) withObject:nil afterDelay:2];
}
- (void)herlaad { [self.tableView reloadData]; }

#pragma mark Menu's
- (void)toonBlad:(UIAlertController *)a van:(UIView *)van {
  [a addAction:[UIAlertAction actionWithTitle:@"Annuleer" style:UIAlertActionStyleCancel handler:nil]];
  a.popoverPresentationController.sourceView = van;
  a.popoverPresentationController.sourceRect = van.bounds;
  [Bovenste() presentViewController:a animated:YES completion:nil];
}
- (void)menu:(NSDictionary *)d sectie:(Sectie *)s van:(UIView *)van {
  NSString *uri = Tekst(d, @"uri"); if (!uri) return;
  UIAlertController *a = [UIAlertController alertControllerWithTitle:Tekst(d, @"name") message:Namen(d) preferredStyle:UIAlertControllerStyleActionSheet];
  void (^voeg)(NSString *, UIAlertActionStyle, void (^)(void)) = ^(NSString *t, UIAlertActionStyle st, void (^h)(void)) {
    [a addAction:[UIAlertAction actionWithTitle:t style:st handler:^(UIAlertAction *x) { h(); }]];
  };
  voeg(@"Aan wachtrij toevoegen", UIAlertActionStyleDefault, ^{ [[Spotify deel] aanWachtrij:uri]; });
  voeg(@"Aan afspeellijst toevoegen…", UIAlertActionStyleDefault, ^{ [self kiesLijst:uri van:van]; });
  if ([_soort isEqual:@"favorieten"]) voeg(@"Uit favorieten verwijderen", UIAlertActionStyleDestructive, ^{
    [[Spotify deel] bibliotheek:NO uri:uri klaar:^(BOOL ok) { if (ok) { [s.dingen removeObject:d]; [self.tableView reloadData]; } }];
  });
  else voeg(@"Bewaren bij favorieten", UIAlertActionStyleDefault, ^{
    [[Spotify deel] bibliotheek:YES uri:uri klaar:^(BOOL ok) { if (ok) Melding(@"Bewaard bij je favorieten"); }];
  });
  NSDictionary *album = Waarde(d, @"album"), *artiest = Reeks(d, @"artists").firstObject;
  BOOL verder = self.navigationController && ![_soort isEqual:@"wachtrij"];
  if (verder && Tekst(album, @"id") && ![_soort isEqual:@"album"])
    voeg(@"Ga naar album", UIAlertActionStyleDefault, ^{ [self.navigationController pushViewController:[Lijst detail:album] animated:YES]; });
  if (verder && Tekst(artiest, @"id")) voeg(@"Ga naar artiest", UIAlertActionStyleDefault, ^{
    [[Spotify deel] haal:[@"/artists/" stringByAppendingString:Tekst(artiest, @"id")] klaar:^(id j, NSString *f, NSInteger st, BOOL oud) {
      [self.navigationController pushViewController:[Lijst detail:j ?: artiest] animated:YES];
    }];
  });
  if ([_soort isEqual:@"playlist"] && [Tekst(_ding, @"owner.id") isEqual:[Spotify deel].mijnId]) voeg(@"Uit deze afspeellijst verwijderen", UIAlertActionStyleDestructive, ^{
    NSString *p = [NSString stringWithFormat:@"/playlists/%@/items", Tekst(self->_ding, @"id")];
    [[Spotify deel] api:@"DELETE" pad:p body:@{@"items":@[@{@"uri":uri}]} klaar:^(id j, NSString *f, NSInteger st) {
      if (f) Melding(f); else { [self laadAlles]; Melding(@"Verwijderd"); }
    }];
  });
  [self toonBlad:a van:van];
}
- (void)kiesLijst:(NSString *)uri van:(UIView *)van {
  [[Spotify deel] haal:@"/me/playlists?limit=50" klaar:^(id j, NSString *fout, NSInteger st, BOOL oud) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Toevoegen aan" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (id p in Reeks(j, @"items")) {
      if (!([Tekst(p, @"owner.id") isEqual:[Spotify deel].mijnId] || [Waarde(p, @"collaborative") boolValue])) continue;
      [a addAction:[UIAlertAction actionWithTitle:Tekst(p, @"name") ?: @"Naamloos" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        [[Spotify deel] api:@"POST" pad:[NSString stringWithFormat:@"/playlists/%@/items", Tekst(p, @"id")] body:@{@"uris":@[uri]}
                      klaar:^(id r, NSString *f, NSInteger s2) { Melding(f ?: @"Toegevoegd"); }];
      }]];
    }
    if (!a.actions.count) { Melding(fout ?: @"Je hebt nog geen eigen afspeellijst. Maak er een bij Afspeellijsten."); return; }
    [self toonBlad:a van:van];
  }];
}
- (void)nieuweLijst {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Nieuwe afspeellijst" message:nil preferredStyle:UIAlertControllerStyleAlert];
  [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.placeholder = @"Naam"; f.autocapitalizationType = UITextAutocapitalizationTypeSentences; }];
  [a addAction:[UIAlertAction actionWithTitle:@"Annuleer" style:UIAlertActionStyleCancel handler:nil]];
  __weak UIAlertController *zwak = a;
  [a addAction:[UIAlertAction actionWithTitle:@"Maak" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
    NSString *n = [[zwak.textFields[0] text] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (!n.length) return;
    [[Spotify deel] api:@"POST" pad:@"/me/playlists" body:@{@"name":n, @"public":@NO} klaar:^(id j, NSString *f, NSInteger s) {
      if (f) Melding(f); else [self laadAlles];
    }];
  }]];
  [self presentViewController:a animated:YES completion:nil];
}
@end
