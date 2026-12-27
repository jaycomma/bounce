#import "Common.h"

static NSString *Token(void) {
  NSString *t = [NSString stringWithContentsOfFile:@"/var/mobile/Library/Bounce/token" encoding:NSUTF8StringEncoding error:nil];
  return [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

void Call(NSString *method, NSString *path, id body, Done done) {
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
