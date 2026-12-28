#import <UIKit/UIKit.h>

@interface Scherm : UIViewController
@end
@implementation Scherm {
  UILabel *_titel;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor colorWithRed:0.957 green:0.945 blue:0.918 alpha:1];
  _titel = [UILabel new];
  _titel.text = @"Nieuwe app";
  _titel.font = [UIFont fontWithName:@"AvenirNext-DemiBold" size:40];
  _titel.textAlignment = NSTextAlignmentCenter;
  [self.view addSubview:_titel];
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  _titel.frame = self.view.bounds; // klopt staand en liggend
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
