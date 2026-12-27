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
#ifdef SNAP
  if ([u.host hasPrefix:@"film-"]) { // bounce://film-<phase>-<phase>-...: shows made-up data and saves 20 pictures a second
    NSArray *p = [[u.host substringFromIndex:5] componentsSeparatedByString:@"-"];
    RootVC *r = (id)self.window.rootViewController;
    [r dismissViewControllerAnimated:NO completion:nil];
    Demo = [p[0] isEqual:@"real"] ? nil : p[0]; [r go:0]; [(TabVC *)r.current vanish]; [(TabVC *)r.current appear];
    __block int n = 0;
    NSString *dir = @"/var/mobile/Library/Bounce/film"; [NSFileManager.defaultManager removeItemAtPath:dir error:nil]; [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2.5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
      [NSTimer scheduledTimerWithTimeInterval:.05 repeats:YES block:^(NSTimer *t) {
        int each = 44;
        if (n % each == 6 && n / each + 1 < (int)p.count) { // "tap" really turns protection on or off, "real" and "wait" show the phone's own state
          NSString *q = p[n / each + 1]; HomeVC *o = (id)r.current;
          if ([@[ @"tap", @"real", @"wait" ] containsObject:q]) { Demo = nil; if ([q isEqual:@"tap"]) [o toggle]; else [o poll]; }
          else if ([q isEqual:@"next"]) { Demo = @"protected2"; [o step:@"/next"]; }
          else if ([q isEqual:@"prev"]) { Demo = @"protected"; [o step:@"/previous"]; }
          else { Demo = q; [o poll]; }
        }
        if (n >= each * (int)p.count) { [t invalidate]; Demo = nil; [@"" writeToFile:[dir stringByAppendingString:@"/done"] atomically:YES encoding:4 error:nil]; return; }
        UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat new]; f.scale = 1; f.opaque = YES;
        NSData *d = [[[UIGraphicsImageRenderer alloc] initWithSize:self.window.bounds.size format:f] JPEGDataWithCompressionQuality:.85 actions:^(UIGraphicsImageRendererContext *c) { [self.window.layer.presentationLayer renderInContext:c.CGContext]; }];
        int k = n++; dispatch_async(dispatch_get_global_queue(0, 0), ^{ [d writeToFile:[NSString stringWithFormat:@"%@/%03d.jpg", dir, k] atomically:NO]; });
      }];
    });
    return YES;
  }
#endif
#ifdef SNAP // test builds only: bounce://shot-<screen> opens a screen and saves a picture of it
  if ([u.host hasPrefix:@"shot-"]) {
    __block NSString *h = [u.host substringFromIndex:5];
    RootVC *r = (id)self.window.rootViewController;
    NSDictionary *m = @{@"home" : @0, @"home2" : @0, @"proxies" : @1, @"conns" : @2, @"history" : @2, @"set1" : @3, @"set2" : @3, @"set3" : @3, @"set4" : @3, @"remote" : @3, @"sites" : @3, @"report" : @3, @"add" : @1};
    if ([h hasPrefix:@"demo"]) { h = [h substringFromIndex:4]; Demo = [h isEqual:@"off"] ? @"off" : @"protected"; if ([h isEqual:@"off"]) h = @"home"; }
    CGRect full = r.view.frame; // small: iPhone SE (1st generation), mid: iPhone 8. This phone's status bar is 24 points taller
    BOOL small = [h hasPrefix:@"small"], mid = [h hasPrefix:@"mid"];
    if (small || mid) { h = @"home"; Demo = @"protected"; r.view.frame = small ? CGRectMake(0, 0, 320, 592) : CGRectMake(0, 0, 375, 691); }
    [UIView setAnimationsEnabled:NO];
    [r dismissViewControllerAnimated:NO completion:nil];
    if (Demo && [m[h] integerValue] == 0) { [(TabVC *)r.current vanish]; [(TabVC *)r.current appear]; }
    [r go:[m[h] integerValue]];
    void (^after)(double, void (^)(void)) = ^(double s, void (^b)(void)) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, s * NSEC_PER_SEC), dispatch_get_main_queue(), b); };
    after(1, ^{ if ([h isEqual:@"proxies"]) [(ProxiesVC *)r.current testShown]; if ([h isEqual:@"history"]) [(ActivityVC *)r.current showTab:1]; if ([h isEqual:@"conns"]) [(ActivityVC *)r.current showTab:0]; });
    after(2.5, ^{
      if ([h isEqual:@"home"] || [h isEqual:@"home2"]) for (UIScrollView *s in r.current.view.subviews) if ([s isKindOfClass:UIScrollView.class]) [s setContentOffset:CGPointMake(0, [h isEqual:@"home2"] ? s.contentSize.height - s.bounds.size.height + 126 : -44) animated:NO];
      if ([h hasPrefix:@"set"]) { UITableView *t = ((SettingsVC *)r.current).table; [t scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:[@[ @0, @2, @5, @6 ][[h characterAtIndex:3] - '1'] integerValue]] atScrollPosition:UITableViewScrollPositionTop animated:NO]; [t layoutIfNeeded]; }
      SEL s = NSSelectorFromString(h);
      if ([@[ @"remote", @"sites", @"report", @"add" ] containsObject:h]) ((void (*)(id, SEL))[r.current methodForSelector:s])(r.current, s);
    });
    after(4, ^{
      UIGraphicsImageRenderer *g = [[UIGraphicsImageRenderer alloc] initWithBounds:self.window.bounds];
      NSData *d = [g PNGDataWithActions:^(id c) { [self.window layoutIfNeeded]; if (![self.window drawViewHierarchyInRect:self.window.bounds afterScreenUpdates:YES]) [self.window.layer renderInContext:((UIGraphicsImageRendererContext *)c).CGContext]; }];
      [d writeToFile:[NSString stringWithFormat:@"/var/mobile/Library/Bounce/shot-%@.png", h] atomically:YES];
      [UIView setAnimationsEnabled:YES]; Demo = nil; r.view.frame = full;
    });
  }
#endif
  return YES;
}
@end

int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"AppDelegate"); } }
