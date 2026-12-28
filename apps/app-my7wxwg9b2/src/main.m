#import <UIKit/UIKit.h>
#import "Spotify.h"
#import "Thema.h"
#import "Hoofd.h"
#import "Aanmelden.h"

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
  ThemaInstellen();
  self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
  self.window.tintColor = KleurAccent();
  self.window.backgroundColor = KleurAchter();
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(wissel) name:SpotifyAanmeldingVeranderd object:nil];
  [self wissel];
  [self.window makeKeyAndVisible];
  return YES;
}
- (void)wissel {
  UIViewController *nieuw = [Spotify deel].aangemeld ? [Hoofd new] : [Aanmelden new];
  UIViewController *oud = self.window.rootViewController;
  if (oud.presentedViewController) [oud dismissViewControllerAnimated:NO completion:nil];
  self.window.rootViewController = nieuw;
}
- (void)applicationDidBecomeActive:(UIApplication *)a { [[Spotify deel] start]; }
- (void)applicationDidEnterBackground:(UIApplication *)a { [[Spotify deel] stop]; }
@end

int main(int argc, char **argv) {
  @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}
