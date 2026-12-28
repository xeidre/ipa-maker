#import "Apparaten.h"
#import "Spotify.h"
#import "Thema.h"

static __weak Apparaten *open_;

@implementation Apparaten {
  NSArray *_apparaten;
  NSString *_status;
  void (^_gekozen)(NSString *);
  NSTimer *_timer;
}
+ (void)toon:(void (^)(NSString *))gekozen {
  if (open_) return;
  Apparaten *a = [[Apparaten alloc] initWithStyle:UITableViewStyleGrouped];
  a->_gekozen = [gekozen copy];
  open_ = a;
  UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:a];
  n.modalPresentationStyle = UIModalPresentationFormSheet;
  [Bovenste() presentViewController:n animated:YES completion:nil];
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.title = @"Afspelen op";
  self.tableView.backgroundColor = KleurAchter();
  self.tableView.separatorColor = KleurPaneel();
  self.tableView.rowHeight = 60;
  self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Sluit" style:UIBarButtonItemStylePlain target:self action:@selector(sluit)];
  self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(laad)];
  _status = @"Apparaten zoeken…";
}
- (void)viewWillAppear:(BOOL)a {
  [super viewWillAppear:a];
  [self laad];
  _timer = [NSTimer scheduledTimerWithTimeInterval:6 target:self selector:@selector(laad) userInfo:nil repeats:YES];
}
- (void)viewWillDisappear:(BOOL)a { [super viewWillDisappear:a]; [_timer invalidate]; _timer = nil; }
- (void)sluit { open_ = nil; [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)laad {
  [[Spotify deel] api:@"GET" pad:@"/me/player/devices" body:nil klaar:^(id j, NSString *fout, NSInteger s) {
    if (!fout) self->_apparaten = Reeks(j, @"devices");
    self->_status = fout ?: (self->_apparaten.count ? nil : @"Geen apparaten gevonden.");
    [self.tableView reloadData];
  }];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _apparaten.count; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
  NSString *uitleg = @"Deze iPad kan zelf geen Spotify-geluid maken. Open Spotify op je telefoon, computer, tv of speaker (zelfde account), speel daar even iets en kies het apparaat hier.";
  return _status ? [NSString stringWithFormat:@"%@\n\n%@", _status, uitleg] : uitleg;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"a"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"a"];
  NSDictionary *d = _apparaten[ip.row];
  BOOL actief = [Waarde(d, @"is_active") boolValue];
  c.backgroundColor = KleurVlak();
  c.textLabel.text = Tekst(d, @"name");
  c.textLabel.font = Vet(17);
  c.textLabel.textColor = actief ? KleurAccent() : KleurTekst();
  c.detailTextLabel.textColor = KleurGrijs();
  c.detailTextLabel.text = [Waarde(d, @"is_restricted") boolValue] ? @"Niet te bedienen" : actief ? @"Actief" : Tekst(d, @"type");
  c.imageView.image = Teken(@"apparaat", 28);
  c.imageView.tintColor = actief ? KleurAccent() : KleurGrijs();
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
  [t deselectRowAtIndexPath:ip animated:YES];
  NSDictionary *d = _apparaten[ip.row];
  NSString *i = Tekst(d, @"id");
  if (!i || [Waarde(d, @"is_restricted") boolValue]) return;
  void (^g)(NSString *) = _gekozen;
  if (g) { [[NSUserDefaults standardUserDefaults] setObject:i forKey:@"apparaat"]; g(i); }
  else [[Spotify deel] kiesApparaat:i];
  [self sluit];
}
@end
