#import "Common.h"

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
  self.window.tintColor = kMint;
  self.window.backgroundColor = kInk;
  self.window.rootViewController = [RootVC new];
  [self.window makeKeyAndVisible];
  return YES;
}
// bounce://random, next, previous, fastest and on, for the Shortcuts app. There
// is deliberately no "off": a web page must not be able to turn protection off.
- (BOOL)application:(UIApplication *)a openURL:(NSURL *)u options:(NSDictionary *)o {
  if ([@[ @"random", @"next", @"previous", @"fastest" ] containsObject:u.host ?: @""]) Call(@"POST", [@"/" stringByAppendingString:u.host], nil, nil);
  if ([u.host isEqual:@"on"]) Call(@"POST", @"/enable", nil, nil);
#ifdef SNAP // test builds only: bounce://shot-<screen> opens a screen and saves a picture of it
  if ([u.host hasPrefix:@"shot-"]) {
    NSString *h = [u.host substringFromIndex:5];
    RootVC *r = (id)self.window.rootViewController;
    NSDictionary *m = @{@"home" : @0, @"home2" : @0, @"proxies" : @1, @"conns" : @2, @"history" : @2, @"set1" : @3, @"set2" : @3, @"set3" : @3, @"remote" : @3, @"sites" : @3};
    [UIView setAnimationsEnabled:NO];
    [r dismissViewControllerAnimated:NO completion:nil];
    [r go:[m[h] integerValue]];
    void (^after)(double, void (^)(void)) = ^(double s, void (^b)(void)) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, s * NSEC_PER_SEC), dispatch_get_main_queue(), b); };
    after(1, ^{ if ([h isEqual:@"proxies"]) [(ProxiesVC *)r.current testShown]; if ([h isEqual:@"history"]) [(ActivityVC *)r.current showTab:1]; if ([h isEqual:@"conns"]) [(ActivityVC *)r.current showTab:0]; });
    after(2.5, ^{
      if ([h isEqual:@"home"] || [h isEqual:@"home2"]) for (UIScrollView *s in r.current.view.subviews) if ([s isKindOfClass:UIScrollView.class]) [s setContentOffset:CGPointMake(0, [h isEqual:@"home2"] ? s.contentSize.height - s.bounds.size.height + 126 : -44) animated:NO];
      if ([h hasPrefix:@"set"]) { UITableView *t = ((SettingsVC *)r.current).table; [t scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:[@[ @0, @2, @5 ][[h characterAtIndex:3] - '1'] integerValue]] atScrollPosition:UITableViewScrollPositionTop animated:NO]; [t layoutIfNeeded]; }
      SEL s = NSSelectorFromString(h);
      if ([@[ @"remote", @"sites" ] containsObject:h]) ((void (*)(id, SEL))[r.current methodForSelector:s])(r.current, s);
    });
    after(4, ^{
      UIGraphicsImageRenderer *g = [[UIGraphicsImageRenderer alloc] initWithBounds:self.window.bounds];
      NSData *d = [g PNGDataWithActions:^(id c) { [self.window layoutIfNeeded]; if (![self.window drawViewHierarchyInRect:self.window.bounds afterScreenUpdates:YES]) [self.window.layer renderInContext:((UIGraphicsImageRendererContext *)c).CGContext]; }];
      [d writeToFile:[NSString stringWithFormat:@"/var/mobile/Library/Bounce/shot-%@.png", h] atomically:YES];
      [UIView setAnimationsEnabled:YES];
    });
  }
#endif
  return YES;
}
@end

int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"AppDelegate"); } }
