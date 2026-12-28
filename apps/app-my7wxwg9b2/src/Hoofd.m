#import "Hoofd.h"
#import "Lijst.h"
#import "Speler.h"
#import "Apparaten.h"
#import "Spotify.h"
#import "Thema.h"

@interface Hoofd () <UITableViewDataSource, UITableViewDelegate>
@end
@implementation Hoofd {
  UITableView *_menu;
  NSArray *_namen;
  NSMutableDictionary *_schermen;
  UINavigationController *_nav;
  Speelbalk *_balk;
  CGFloat _toetsen;
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = KleurVlak();
  _namen = @[@"Start", @"Zoeken", @"Afspeellijsten", @"Favorieten", @"Albums", @"Artiesten", @"Apparaten", @"Afmelden"];
  _schermen = [NSMutableDictionary dictionary];
  _menu = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
  _menu.backgroundColor = KleurPaneel(); _menu.separatorStyle = UITableViewCellSeparatorStyleNone;
  _menu.rowHeight = 56; _menu.dataSource = self; _menu.delegate = self;
  _menu.contentInset = UIEdgeInsetsMake(20, 0, 0, 0);
  _nav = [UINavigationController new];
  [self addChildViewController:_nav]; [self.view addSubview:_nav.view]; [_nav didMoveToParentViewController:self];
  _balk = [Speelbalk new];
  [self.view addSubview:_menu]; [self.view addSubview:_balk];
  [self kies:0];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(toetsenbord:) name:UIKeyboardWillChangeFrameNotification object:nil];
  [[Spotify deel] start];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)toetsenbord:(NSNotification *)n {
  CGRect r = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
  _toetsen = MAX(0, self.view.bounds.size.height - r.origin.y);
  [self.view setNeedsLayout];
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height, m = W > H ? 220 : 180;
  _menu.frame = CGRectMake(0, 0, m, H - 90);
  // Bij een open toetsenbord loopt de inhoud tot net erboven
  _nav.view.frame = CGRectMake(m + 1, 0, W - m - 1, _toetsen > 0 ? H - _toetsen : H - 91);
  _balk.frame = CGRectMake(0, H - 90, W, 90);
}
- (void)kies:(NSInteger)i {
  NSString *n = _namen[i];
  Lijst *l = _schermen[n];
  if (!l) {
    l = i == 0 ? [Lijst start] : i == 1 ? [Lijst zoeken] : i == 2 ? [Lijst afspeellijsten] : i == 3 ? [Lijst favorieten] : i == 4 ? [Lijst albums] : [Lijst artiesten];
    _schermen[n] = l;
  }
  [_nav setViewControllers:@[l] animated:NO];
  [_menu selectRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] animated:NO scrollPosition:UITableViewScrollPositionNone];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _namen.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"m"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"m"];
  c.backgroundColor = KleurPaneel();
  UIView *v = [UIView new]; v.backgroundColor = KleurVlak(); c.selectedBackgroundView = v;
  c.textLabel.text = _namen[ip.row];
  c.textLabel.font = Vet(17);
  c.textLabel.textColor = ip.row >= 6 ? KleurGrijs() : KleurTekst();
  c.textLabel.highlightedTextColor = KleurAccent();
  return c;
}
- (NSIndexPath *)tableView:(UITableView *)t willSelectRowAtIndexPath:(NSIndexPath *)ip {
  [self.view endEditing:YES];
  if (ip.row == 6) { [Apparaten toon:nil]; return nil; }
  if (ip.row == 7) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Afmelden?" message:@"Je Client ID blijft bewaard." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Annuleer" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Meld af" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [[Spotify deel] afmelden]; }]];
    [self presentViewController:a animated:YES completion:nil];
    return nil;
  }
  return ip;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip { [self kies:ip.row]; }
@end
