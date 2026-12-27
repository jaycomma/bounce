#import "Common.h"

static NSString *Token(void) {
  NSString *t = [NSString stringWithContentsOfFile:@"/var/mobile/Library/Bounce/token" encoding:NSUTF8StringEncoding error:nil];
  return [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

#ifdef SNAP
NSString *Demo;
static id Fake(NSString *path) {
  static int n; n++;
  BOOL on = [Demo hasPrefix:@"protected"];
  NSString *px = [Demo hasSuffix:@"2"] ? @"Frankfurt 07" : @"Amsterdam 12";
  if ([path isEqual:@"/status"] || [@[ @"/enable", @"/disable", @"/next", @"/previous", @"/random" ] containsObject:path]) return @{@"phase" : on ? @"protected" : Demo, @"exit_ip" : !on ? @"" : [Demo hasSuffix:@"2"] ? @"203.0.113.207" : @"203.0.113.57", @"city" : !on ? @"" : [Demo hasSuffix:@"2"] ? @"Frankfurt, Hesse DE" : @"Amsterdam, North Holland NL", @"warning" : @"", @"error" : @"", @"group" : @"x", @"group_name" : @"My proxies", @"proxy" : px, @"count" : @50, @"uptime" : @(724 + n / 2), @"lan" : @"192.168.1.20", @"local" : @"192.168.1.20", @"show_ip" : @YES, @"fav" : @YES};
  if ([path isEqual:@"/realip"]) return @{@"ip" : @"198.51.100.24", @"city" : @"Phoenix, Arizona US"};
  if ([path isEqual:@"/connections"]) return @{@"down" : @(n * 400000 + 300000 * sin(n * .7)), @"up" : @(n * 70000 + 50000 * sin(n)), @"memory" : @31000000, @"list" : @[ @{@"id" : @"1", @"host" : @"www.wikipedia.org:443", @"app" : @"Safari and web views", @"path" : @"", @"up" : @5200, @"down" : @183000}, @{@"id" : @"2", @"host" : @"api.weather.example:443", @"app" : @"Weather", @"path" : @"/Applications/Weather.app", @"up" : @2100, @"down" : @48200}, @{@"id" : @"3", @"host" : @"maps.example.com:443", @"app" : @"Maps", @"path" : @"/Applications/Maps.app", @"up" : @9100, @"down" : @912000} ]};
  if ([path isEqual:@"/groups"]) return @[ @{@"id" : @"x", @"name" : @"My proxies", @"count" : @50, @"active" : @YES, @"link" : @NO}, @{@"id" : @"y", @"name" : @"Travel", @"count" : @12, @"active" : @NO, @"link" : @YES} ];
  if ([path isEqual:@"/proxies"]) { NSMutableArray *a = [NSMutableArray new]; for (NSString *c in @[ @"Amsterdam", @"Frankfurt", @"London", @"Madrid" ]) for (int i = 1; i < 13; i++) [a addObject:[NSString stringWithFormat:@"%@ %02d", c, i]]; return @{@"name" : @"My proxies", @"now" : px, @"tags" : a, @"favs" : @[ px, @"Amsterdam 02" ], @"recent" : @[ px ], @"delays" : @{@"Amsterdam 09" : @212, @"Amsterdam 10" : @187, @"Amsterdam 11" : @940, @"Amsterdam 12" : @164, @"Frankfurt 01" : @233, @"Frankfurt 02" : @(-1), @"Frankfurt 03" : @301}, @"testing" : @0}; }
  return nil;
}
#endif

void Call(NSString *method, NSString *path, id body, Done done) {
#ifdef SNAP
  id fake = Demo ? Fake(path) : nil;
  if (fake) { dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(fake, nil); }); return; }
#endif
  static NSURLSession *s;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    c.connectionProxyDictionary = @{};
    c.HTTPMaximumConnectionsPerHost = 16;
    c.timeoutIntervalForRequest = 90;
    s = [NSURLSession sessionWithConfiguration:c];
  });
  NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[@"http://127.0.0.1:9191" stringByAppendingString:path]]];
  r.HTTPMethod = method;
  [r setValue:[@"Bearer " stringByAppendingString:Token()] forHTTPHeaderField:@"Authorization"];
  if (body) r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
  [[s dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *resp, NSError *e) {
    id j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
    NSString *err = nil;
    if (e) err = @"The Bounce service isn't running.";
    else if (((NSHTTPURLResponse *)resp).statusCode >= 400) err = ([j isKindOfClass:NSDictionary.class] ? j[@"error"] : nil) ?: @"Something went wrong.";
    dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(j, err); });
  }] resume];
}

NSString *Cap(NSString *s) { return s.length ? [[s substringToIndex:1].uppercaseString stringByAppendingString:[s substringFromIndex:1]] : s; }
NSString *Bytes(long long n) {
  if (n < 1000) return [NSString stringWithFormat:@"%lld B", n];
  double v = n / 1e3; NSString *u = @"KB";
  if (v >= 1000) { v /= 1e3; u = @"MB"; }
  if (v >= 1000) { v /= 1e3; u = @"GB"; }
  return [NSString stringWithFormat:v < 10 ? @"%.1f %@" : @"%.0f %@", v, u];
}
void Tick(void) { [[UISelectionFeedbackGenerator new] selectionChanged]; }
void Thump(void) { [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred]; }

UIViewController *TopVC(void) {
  UIViewController *v = UIApplication.sharedApplication.windows.firstObject.rootViewController;
  while (v.presentedViewController && !v.presentedViewController.isBeingDismissed) v = v.presentedViewController;
  return v;
}
void Alert(NSString *t, NSString *m) {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
  [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
  [TopVC() presentViewController:a animated:YES completion:nil];
}
void Confirm(NSString *t, NSString *m, NSString *b, BOOL red, void (^then)(void)) {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
  [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
  [a addAction:[UIAlertAction actionWithTitle:b style:red ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault handler:^(id z) { then(); }]];
  [TopVC() presentViewController:a animated:YES completion:nil];
}
void Ask(NSString *t, NSString *m, NSString *text, NSString *hint, NSString *b, UIKeyboardType k, void (^then)(NSString *)) {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
  [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
    f.text = text; f.placeholder = hint; f.keyboardType = k; f.clearButtonMode = UITextFieldViewModeAlways;
    f.keyboardAppearance = UIKeyboardAppearanceDark;
    if (k != UIKeyboardTypeDefault) { f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.autocorrectionType = UITextAutocorrectionTypeNo; }
  }];
  __weak UIAlertController *w = a;
  [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
  [a addAction:[UIAlertAction actionWithTitle:b style:UIAlertActionStyleDefault handler:^(id z) { then(w.textFields[0].text ?: @""); }]];
  [TopVC() presentViewController:a animated:YES completion:nil];
}
