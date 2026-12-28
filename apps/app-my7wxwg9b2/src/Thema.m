#import "Thema.h"
#import "HTTPS.h"
#import <CommonCrypto/CommonDigest.h>

#define RGB(r,g,b) [UIColor colorWithRed:(r)/255.0 green:(g)/255.0 blue:(b)/255.0 alpha:1]
UIColor *KleurAchter(void) { return RGB(18,18,18); }
UIColor *KleurPaneel(void) { return RGB(8,8,8); }
UIColor *KleurVlak(void) { return RGB(38,38,38); }
UIColor *KleurTekst(void) { return RGB(244,241,234); }
UIColor *KleurGrijs(void) { return RGB(160,160,160); }
UIColor *KleurAccent(void) { return RGB(46,212,122); }

void ThemaInstellen(void) {
  [[UINavigationBar appearance] setBarStyle:UIBarStyleBlack];
  [[UINavigationBar appearance] setBarTintColor:KleurAchter()];
  [[UINavigationBar appearance] setTranslucent:NO];
  [[UISearchBar appearance] setBarStyle:UIBarStyleBlack];
  [[UITextField appearance] setKeyboardAppearance:UIKeyboardAppearanceDark];
}
UIFont *Letter(CGFloat m) { return [UIFont fontWithName:@"AvenirNext-Regular" size:m]; }
UIFont *Vet(CGFloat m) { return [UIFont fontWithName:@"AvenirNext-DemiBold" size:m]; }
UILabel *Label(UIFont *f, UIColor *k) { UILabel *l = [UILabel new]; l.font = f; l.textColor = k; return l; }
UIButton *Pil(NSString *titel, BOOL gevuld) {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
  [b setTitle:titel forState:UIControlStateNormal];
  b.titleLabel.font = Vet(15);
  b.layer.cornerRadius = 22;
  if (gevuld) { b.backgroundColor = KleurAccent(); [b setTitleColor:KleurPaneel() forState:UIControlStateNormal]; }
  else { b.layer.borderWidth = 1; b.layer.borderColor = KleurGrijs().CGColor; [b setTitleColor:KleurTekst() forState:UIControlStateNormal]; }
  [b setTitleColor:[UIColor colorWithWhite:0.5 alpha:1] forState:UIControlStateHighlighted];
  return b;
}
NSString *Tijd(long long ms) {
  long long s = ms / 1000; if (s < 0) s = 0;
  if (s >= 3600) return [NSString stringWithFormat:@"%lld:%02lld:%02lld", s / 3600, s / 60 % 60, s % 60];
  return [NSString stringWithFormat:@"%lld:%02lld", s / 60, s % 60];
}
id Waarde(id d, NSString *pad) {
  for (NSString *k in [pad componentsSeparatedByString:@"."]) {
    if (![d isKindOfClass:[NSDictionary class]]) return nil;
    d = d[k];
  }
  return d == [NSNull null] ? nil : d;
}
NSString *Tekst(id d, NSString *pad) { id w = Waarde(d, pad); return [w isKindOfClass:[NSString class]] ? w : nil; }
NSArray *Reeks(id d, NSString *pad) { id w = Waarde(d, pad); return [w isKindOfClass:[NSArray class]] ? w : nil; }
NSString *Namen(NSDictionary *d) {
  NSMutableArray *a = [NSMutableArray array];
  for (id x in Reeks(d, @"artists")) if (Tekst(x, @"name")) [a addObject:Tekst(x, @"name")];
  return a.count ? [a componentsJoinedByString:@", "] : Tekst(d, @"show.name") ?: @"";
}

UIImage *Teken(NSString *n, CGFloat m) {
  static NSCache *cache; if (!cache) cache = [NSCache new];
  NSString *sleutel = [NSString stringWithFormat:@"%@%.0f", n, m];
  UIImage *klaar = [cache objectForKey:sleutel]; if (klaar) return klaar;
  UIGraphicsBeginImageContextWithOptions(CGSizeMake(m, m), NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGContextScaleCTM(c, m / 24.0, m / 24.0);
  [[UIColor blackColor] set];
  UIBezierPath *p = [UIBezierPath bezierPath];
  p.lineWidth = 2; p.lineCapStyle = kCGLineCapRound; p.lineJoinStyle = kCGLineJoinRound;
#define M(x,y) [p moveToPoint:CGPointMake(x,y)]
#define L(x,y) [p addLineToPoint:CGPointMake(x,y)]
#define BALK(x,y,b,h) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x,y,b,h) cornerRadius:1] fill]
#define BOL(x,y,d) [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x,y,d,d)] fill]
  if ([n isEqual:@"speel"]) { M(6,3); L(21,12); L(6,21); [p closePath]; [p fill]; }
  else if ([n isEqual:@"pauze"]) { BALK(5,3,5,18); BALK(14,3,5,18); }
  else if ([n isEqual:@"volgende"]) { M(4,4); L(17,12); L(4,20); [p closePath]; [p fill]; BALK(17,4,3,16); }
  else if ([n isEqual:@"vorige"]) { M(20,4); L(7,12); L(20,20); [p closePath]; [p fill]; BALK(4,4,3,16); }
  else if ([n isEqual:@"shuffle"]) {
    M(3,7); L(7,7); L(15,17); L(20,17); M(3,17); L(7,17); L(15,7); L(20,7);
    M(18,4); L(21,7); L(18,10); M(18,14); L(21,17); L(18,20); [p stroke];
  } else if ([n hasPrefix:@"herhaal"]) {
    M(4,12); L(4,7); L(19,7); M(16,4); L(19,7); L(16,10); M(20,12); L(20,17); L(5,17); M(8,14); L(5,17); L(8,20); [p stroke];
    if ([n isEqual:@"herhaal1"]) [@"1" drawAtPoint:CGPointMake(10, 6.5) withAttributes:@{NSFontAttributeName:[UIFont boldSystemFontOfSize:9]}];
  } else if ([n hasPrefix:@"hart"]) {
    M(12,20);
    [p addCurveToPoint:CGPointMake(3,9) controlPoint1:CGPointMake(7,16) controlPoint2:CGPointMake(3,13)];
    [p addCurveToPoint:CGPointMake(12,7) controlPoint1:CGPointMake(3,3.5) controlPoint2:CGPointMake(10,3)];
    [p addCurveToPoint:CGPointMake(21,9) controlPoint1:CGPointMake(14,3) controlPoint2:CGPointMake(21,3.5)];
    [p addCurveToPoint:CGPointMake(12,20) controlPoint1:CGPointMake(21,13) controlPoint2:CGPointMake(17,16)];
    [p closePath]; if ([n isEqual:@"hartvol"]) [p fill]; [p stroke];
  } else if ([n isEqual:@"apparaat"]) {
    p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5,2,14,20) cornerRadius:2]; p.lineWidth = 2; [p stroke];
    BOL(8.5,11,7); BOL(10.5,5,3);
  } else if ([n isEqual:@"rij"]) { M(3,6); L(21,6); M(3,12); L(21,12); M(3,18); L(13,18); [p stroke]; }
  else if ([n isEqual:@"omlaag"]) { M(5,9); L(12,16); L(19,9); [p stroke]; }
  else if ([n isEqual:@"meer"]) { for (int i = 0; i < 3; i++) BOL(3 + i * 7.5, 10.5, 3); }
  else if ([n isEqual:@"volume"]) {
    M(3,9); L(7,9); L(12,4); L(12,20); L(7,15); L(3,15); [p closePath]; [p fill];
    p = [UIBezierPath bezierPathWithArcCenter:CGPointMake(12,12) radius:6 startAngle:-0.8 endAngle:0.8 clockwise:YES]; p.lineWidth = 2; [p stroke];
  }
  UIImage *i = [UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
  UIGraphicsEndImageContext();
  [cache setObject:i forKey:sleutel];
  return i;
}
UIButton *Knop(NSString *t, CGFloat m, id doel, SEL actie) {
  UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
  [b setImage:Teken(t, m) forState:UIControlStateNormal];
  b.tintColor = KleurTekst();
  [b addTarget:doel action:actie forControlEvents:UIControlEventTouchUpInside];
  return b;
}

NSString *Hoes(NSArray *images, int breed) {
  NSString *beste = nil; int maat = 0;
  for (id i in images) {
    NSString *u = Tekst(i, @"url"); if (!u) continue;
    int w = [Waarde(i, @"width") intValue]; if (!w) w = 640;
    if (!beste || (maat < breed && w > maat) || (w >= breed && w < maat)) { beste = u; maat = w; }
  }
  return beste;
}

// ---- Afbeeldingen: hooguit 3 tegelijk, laatst gevraagde eerst ----
static NSCache *geheugen;
static NSMutableArray *wachtend;
static NSMutableDictionary *vragers;
static int bezig;

static NSString *CachePad(NSString *url) {
  const char *s = url.UTF8String; unsigned char h[CC_SHA1_DIGEST_LENGTH]; CC_SHA1(s, (CC_LONG)strlen(s), h);
  NSMutableString *n = [NSMutableString stringWithString:@"hoes-"];
  for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) [n appendFormat:@"%02x", h[i]];
  return [[NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject] stringByAppendingPathComponent:n];
}
static void Geef(NSString *url, UIImage *img) {
  if (img) [geheugen setObject:img forKey:url cost:(NSUInteger)(img.size.width * img.size.height * 4)];
  for (void (^b)(UIImage *) in vragers[url]) b(img);
  [vragers removeObjectForKey:url];
}
static void Volgende(void) {
  while (bezig < 3 && wachtend.count) {
    NSString *url = wachtend.lastObject; [wachtend removeLastObject];
    bezig++;
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
      UIImage *img = [UIImage imageWithContentsOfFile:CachePad(url)];
      dispatch_async(dispatch_get_main_queue(), ^{
        if (img) { bezig--; Geef(url, img); Volgende(); return; }
        [HTTPS get:url klaar:^(HTTPSAntwoord *a) {
          UIImage *n = a.status == 200 ? [UIImage imageWithData:a.data] : nil;
          if (n) [a.data writeToFile:CachePad(url) atomically:YES];
          bezig--; Geef(url, n); Volgende();
        }];
      });
    });
  }
}
@implementation Plaatje { NSString *_url; }
- (instancetype)initWithFrame:(CGRect)f {
  if ((self = [super initWithFrame:f])) { self.contentMode = UIViewContentModeScaleAspectFill; self.clipsToBounds = YES; self.backgroundColor = KleurVlak(); }
  return self;
}
- (void)laad:(NSString *)url {
  if (url && [url isEqual:_url] && self.image) return;
  _url = [url copy]; self.image = nil;
  if (!url) return;
  if (!geheugen) { geheugen = [NSCache new]; geheugen.totalCostLimit = 12 * 1024 * 1024; wachtend = [NSMutableArray array]; vragers = [NSMutableDictionary dictionary]; }
  UIImage *img = [geheugen objectForKey:url];
  if (img) { self.image = img; return; }
  __weak Plaatje *ik = self;
  void (^b)(UIImage *) = ^(UIImage *i) { Plaatje *p = ik; if (p && [p->_url isEqual:url]) p.image = i; };
  if (vragers[url]) {
    [vragers[url] addObject:[b copy]];
    if ([wachtend containsObject:url]) { [wachtend removeObject:url]; [wachtend addObject:url]; }
  } else { vragers[url] = [NSMutableArray arrayWithObject:[b copy]]; [wachtend addObject:url]; }
  Volgende();
}
@end

UIViewController *Bovenste(void) {
  UIViewController *v = [UIApplication sharedApplication].keyWindow.rootViewController;
  while (v.presentedViewController && !v.presentedViewController.isBeingDismissed) v = v.presentedViewController;
  return v;
}
void Melding(NSString *tekst) {
  if (!tekst.length) return;
  UIView *doel = Bovenste().view; if (!doel) return;
  [[doel viewWithTag:7777] removeFromSuperview];
  CGFloat b = MIN(520, doel.bounds.size.width - 40);
  UILabel *l = Label(Vet(15), KleurPaneel());
  l.numberOfLines = 0; l.textAlignment = NSTextAlignmentCenter; l.text = tekst;
  CGFloat h = [l sizeThatFits:CGSizeMake(b - 30, 200)].height + 24;
  UIView *v = [[UIView alloc] initWithFrame:CGRectMake((doel.bounds.size.width - b) / 2, doel.bounds.size.height - h - 110, b, h)];
  v.backgroundColor = KleurTekst(); v.layer.cornerRadius = 10; v.tag = 7777; v.userInteractionEnabled = NO;
  v.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
  l.frame = CGRectInset(v.bounds, 15, 12); [v addSubview:l];
  [doel addSubview:v];
  [UIView animateWithDuration:0.3 delay:MIN(7, 2 + tekst.length / 30.0) options:0 animations:^{ v.alpha = 0; } completion:^(BOOL k) { [v removeFromSuperview]; }];
}
