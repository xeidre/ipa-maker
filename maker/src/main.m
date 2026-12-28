#import <UIKit/UIKit.h>
#import <objc/message.h>
#import "HTTPS.h"

@interface Scherm : UIViewController <UIWebViewDelegate, UIDocumentInteractionControllerDelegate>
@end
@implementation Scherm {
  UIWebView *_web; UIDocumentInteractionController *_delen; NSMutableDictionary *_verbinding; CGFloat _toetsenbord; BOOL _bezig;
}
- (NSString *)pad:(NSString *)naam {
  NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES)[0];
  return [docs stringByAppendingPathComponent:naam.lastPathComponent];
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor colorWithRed:0.09 green:0.196 blue:0.227 alpha:1];
  _verbinding = [NSMutableDictionary dictionary];
  NSData *d = [NSData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"verbinding" ofType:@"json"]];
  if (d) [_verbinding addEntriesFromDictionary:[NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] ?: @{}];
  [_verbinding addEntriesFromDictionary:[[NSUserDefaults standardUserDefaults] dictionaryForKey:@"verbinding"] ?: @{}];
  _web = [[UIWebView alloc] initWithFrame:self.view.bounds];
  _web.delegate = self; _web.scrollView.scrollEnabled = NO; _web.scrollView.bounces = NO;
  _web.keyboardDisplayRequiresUserAction = NO; _web.dataDetectorTypes = UIDataDetectorTypeNone;
  _web.opaque = NO; _web.backgroundColor = [UIColor clearColor];
  [self.view addSubview:_web];
  [_web loadRequest:[NSURLRequest requestWithURL:[[NSBundle mainBundle] URLForResource:@"index" withExtension:@"html"]]];
  NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
  [nc addObserver:self selector:@selector(toetsenbord:) name:UIKeyboardWillChangeFrameNotification object:nil];
  [nc addObserver:self selector:@selector(toetsenbordKlaar:) name:UIKeyboardDidShowNotification object:nil];
  [nc addObserver:self selector:@selector(terug:) name:UIApplicationDidBecomeActiveNotification object:nil];
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGRect r = self.view.bounds; r.size.height -= _toetsenbord; _web.frame = r; _web.scrollView.contentOffset = CGPointZero;
}
- (void)toetsenbord:(NSNotification *)n {
  CGRect k = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
  _toetsenbord = MAX(0, CGRectGetMaxY(self.view.bounds) - CGRectGetMinY(k));
  [self.view setNeedsLayout];
}
- (void)toetsenbordKlaar:(NSNotification *)n { _web.scrollView.contentOffset = CGPointZero; [_web stringByEvaluatingJavaScriptFromString:@"window.App&&App.toetsenbord()"]; }
- (void)terug:(NSNotification *)n { [_web stringByEvaluatingJavaScriptFromString:@"window.App&&App.terug()"]; }

#pragma mark Brug met de pagina
- (BOOL)webView:(UIWebView *)w shouldStartLoadWithRequest:(NSURLRequest *)r navigationType:(UIWebViewNavigationType)t {
  if ([r.URL.scheme isEqual:@"brug"]) { dispatch_async(dispatch_get_main_queue(), ^{ [self haalOpdrachten]; }); return NO; }
  return r.URL.isFileURL;
}
- (void)haalOpdrachten {
  NSString *s = [_web stringByEvaluatingJavaScriptFromString:@"Brug.haal()"];
  NSArray *l = [NSJSONSerialization JSONObjectWithData:[s dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL];
  for (NSDictionary *o in l) {
    NSNumber *nr = o[@"nr"];
    [self doe:o[@"wat"] met:o[@"met"] klaar:^(NSDictionary *uit, BOOL laatste) { [self stuur:uit nr:nr laatste:laatste]; }];
  }
}
- (void)stuur:(NSDictionary *)uit nr:(NSNumber *)nr laatste:(BOOL)laatste {
  NSString *j = [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:uit options:0 error:NULL] encoding:NSUTF8StringEncoding];
  j = [[j stringByReplacingOccurrencesOfString:@"\u2028" withString:@"\\u2028"] stringByReplacingOccurrencesOfString:@"\u2029" withString:@"\\u2029"];
  [_web stringByEvaluatingJavaScriptFromString:[NSString stringWithFormat:@"Brug.terug(%@,%@,%d)", nr, j, laatste]];
}
- (NSDictionary *)koppen:(NSString *)accept {
  return @{@"Authorization": [@"Bearer " stringByAppendingString:_verbinding[@"token"] ?: @""], @"Accept": accept,
           @"X-GitHub-Api-Version": @"2022-11-28", @"Content-Type": @"application/json", @"User-Agent": @"IPA-Maker"};
}
- (NSString *)url:(NSString *)pad { return [NSString stringWithFormat:@"https://api.github.com/repos/%@%@", _verbinding[@"repo"] ?: @"", pad]; }

- (void)doe:(NSString *)wat met:(NSDictionary *)m klaar:(void (^)(NSDictionary *, BOOL))klaar {
  if ([wat isEqual:@"begin"]) {
    klaar(@{@"repo": _verbinding[@"repo"] ?: @"", @"tak": _verbinding[@"tak"] ?: @"main", @"heeftToken": @([_verbinding[@"token"] length] > 0)}, YES);
  } else if ([wat isEqual:@"verbind"]) {
    NSDictionary *v = @{@"repo": m[@"repo"], @"token": m[@"token"], @"tak": @"main"};
    [_verbinding addEntriesFromDictionary:v]; [[NSUserDefaults standardUserDefaults] setObject:v forKey:@"verbinding"]; klaar(@{}, YES);
  } else if ([wat isEqual:@"api"]) {
    NSData *b = m[@"body"] ? [NSJSONSerialization dataWithJSONObject:m[@"body"] options:0 error:NULL] : nil;
    NSString *accept = [m[@"ruw"] boolValue] ? @"application/vnd.github.raw+json" : @"application/vnd.github+json";
    [HTTPS methode:m[@"methode"] ?: @"GET" url:[self url:m[@"pad"]] headers:[self koppen:accept] body:b klaar:^(HTTPSAntwoord *a) {
      klaar(@{@"status": @(a.status), @"fout": a.fout ?: @"", @"tekst": [a tekst] ?: @""}, YES);
    }];
  } else if ([wat isEqual:@"download"]) {
    [HTTPS download:[self url:m[@"pad"]] headers:[self koppen:@"application/vnd.github.raw+json"] naar:[self pad:m[@"bestand"]]
          voortgang:^(double deel) { klaar(@{@"deel": @(deel)}, NO); }
              klaar:^(HTTPSAntwoord *a) { klaar(@{@"status": @(a.status), @"fout": a.fout ?: @""}, YES); }];
  } else if ([wat isEqual:@"installeer"]) {
    [self installeer:[self pad:m[@"bestand"]] bundel:m[@"bundel"] klaar:^(BOOL ok) { klaar(@{@"gelukt": @(ok), @"filza": @([self heeftFilza])}, YES); }];
  } else if ([wat isEqual:@"filza"]) {
    NSString *p = [[self pad:m[@"bestand"]] stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    klaar(@{@"gelukt": @([[UIApplication sharedApplication] openURL:[NSURL URLWithString:[@"filza://view" stringByAppendingString:p]]])}, YES);
  } else if ([wat isEqual:@"delen"]) {
    _delen = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:[self pad:m[@"bestand"]]]];
    _delen.UTI = @"com.apple.itunes.ipa"; _delen.delegate = self;
    CGRect r = CGRectMake([m[@"x"] doubleValue], [m[@"y"] doubleValue], 1, 1);
    klaar(@{@"gelukt": @([_delen presentOptionsMenuFromRect:r inView:_web animated:YES])}, YES);
  } else if ([wat isEqual:@"open"]) {
    id ws = [self werkruimte]; SEL s = NSSelectorFromString(@"openApplicationWithBundleID:");
    klaar(@{@"gelukt": @([ws respondsToSelector:s] ? ((BOOL (*)(id, SEL, id))objc_msgSend)(ws, s, m[@"bundel"]) : NO)}, YES);
  } else klaar(@{}, YES);
}
- (BOOL)heeftFilza { return [[UIApplication sharedApplication] canOpenURL:[NSURL URLWithString:@"filza://view/"]]; }
- (id)werkruimte {
  Class k = NSClassFromString(@"LSApplicationWorkspace"); SEL s = NSSelectorFromString(@"defaultWorkspace");
  return [k respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(k, s) : nil;
}
// Rechtstreeks installeren lukt enkel op een jailbreak met AppSync. Anders biedt de pagina Filza of "Open in" aan.
- (void)installeer:(NSString *)bestand bundel:(NSString *)bundel klaar:(void (^)(BOOL))klaar {
  if (_bezig) { klaar(NO); return; }
  _bezig = YES; id ws = [self werkruimte];
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    BOOL ok = NO; NSFileManager *fm = [NSFileManager defaultManager];
    NSString *kopie = [NSTemporaryDirectory() stringByAppendingPathComponent:@"installeren.ipa"]; // de installer kan het bestand weghalen
    @try {
      [fm removeItemAtPath:kopie error:NULL]; SEL s = NSSelectorFromString(@"installApplication:withOptions:");
      if ([fm copyItemAtPath:bestand toPath:kopie error:NULL] && [ws respondsToSelector:s])
        ok = ((BOOL (*)(id, SEL, id, id))objc_msgSend)(ws, s, [NSURL fileURLWithPath:kopie], @{@"CFBundleIdentifier": bundel ?: @""});
    } @catch (NSException *e) { ok = NO; }
    [fm removeItemAtPath:kopie error:NULL];
    dispatch_async(dispatch_get_main_queue(), ^{ self->_bezig = NO; klaar(ok); });
  });
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
  self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
  self.window.rootViewController = [Scherm new];
  [self.window makeKeyAndVisible];
  return YES;
}
@end
int main(int argc, char **argv) {
  @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}
