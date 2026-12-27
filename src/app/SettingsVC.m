#import "Common.h"
#import "qr.h"
#import <UserNotifications/UserNotifications.h>
#import <sys/utsname.h>

// A sheet that slides up with a title, some content and a Done button.
@interface Sheet : UIViewController
@property(nonatomic) UIView *content;
@property(nonatomic, copy) NSString *button;
@property(nonatomic, copy) void (^done)(void);
@end
@implementation Sheet
- (void)viewDidLoad {
  [super viewDidLoad];
  self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
  Aurora *a = [[Aurora alloc] initWithFrame:self.view.bounds]; [a tint:kMint and:Hex(0x12A5C9, 1)]; Pin(a, self.view, UIEdgeInsetsZero);
  __weak Sheet *w = self;
  Press *b = [Press title:_button ?: @"Done" icon:nil tap:^{ void (^d)(void) = w.done; [w dismissViewControllerAnimated:YES completion:d]; }]; b.primary = YES; [b.heightAnchor constraintEqualToConstant:54].active = YES;
  UIStackView *s = Stack(YES, 16, @[ Text(self.title, Round(26, UIFontWeightHeavy), kText), _content, b ]);
  s.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:s];
  UILayoutGuide *g = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[ [s.topAnchor constraintEqualToAnchor:g.topAnchor constant:26], [s.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:22], [s.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22] ]];
}
@end

@implementation SettingsVC { NSDictionary *_all, *_s; NSArray *_sections; UIActivityIndicatorView *_spin; BOOL _entered; }
@synthesize table = _table;
- (void)viewDidLoad {
  [super viewDidLoad];
  _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium]; _spin.color = kMint;
  UIStackView *top = Stack(NO, 10, @[ Text(@"Settings", Round(30, UIFontWeightHeavy), kText), [UIView new], _spin ]);
  top.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:top];
  _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
  _table.backgroundColor = UIColor.clearColor; _table.separatorColor = Hex(0xFFFFFF, .07); _table.dataSource = (id)self; _table.delegate = (id)self; _table.contentInset = UIEdgeInsetsMake(-10, 0, 100, 0); _table.indicatorStyle = UIScrollViewIndicatorStyleWhite; _table.rowHeight = 54;
  FadeBox *fb = [[FadeBox alloc] initWith:_table]; [self.view insertSubview:fb atIndex:0];
  UILayoutGuide *g = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[ [top.topAnchor constraintEqualToAnchor:g.topAnchor constant:8], [top.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [top.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-22], [top.heightAnchor constraintEqualToConstant:38], [fb.topAnchor constraintEqualToAnchor:top.bottomAnchor constant:8], [fb.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor], [fb.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor], [fb.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor] ]];
}
- (void)appear { [super appear]; [self load]; }

- (void)load {
  Call(@"GET", @"/settings", nil, ^(id j, NSString *e) {
    if (e) { Toast(@"exclamationmark.triangle.fill", e, kAmber); return; }
    NSArray *old = self->_sections;
    self->_all = j; self->_s = j[@"settings"];
    [self build];
    if (old.count != self->_sections.count) { [self->_table reloadData]; if (!self->_entered && self.view.window) { self->_entered = YES; self->_table.alpha = 0; self->_table.transform = CGAffineTransformMakeTranslation(0, 30); Spring(.6, 0, .85, ^{ self->_table.alpha = 1; self->_table.transform = CGAffineTransformIdentity; }, nil); } return; }
    // rows that belong to a switch slide in and out with it
    [self->_table performBatchUpdates:^{
      for (NSUInteger s = 0; s < old.count; s++) {
        NSArray *a = [old[s][1] valueForKey:@"k"], *b = [self->_sections[s][1] valueForKey:@"k"];
        NSMutableArray *del = [NSMutableArray new], *ins = [NSMutableArray new];
        for (NSUInteger i = 0; i < a.count; i++) if (![b containsObject:a[i]]) [del addObject:[NSIndexPath indexPathForRow:i inSection:s]];
        for (NSUInteger i = 0; i < b.count; i++) if (![a containsObject:b[i]]) [ins addObject:[NSIndexPath indexPathForRow:i inSection:s]];
        [self->_table deleteRowsAtIndexPaths:del withRowAnimation:UITableViewRowAnimationFade];
        [self->_table insertRowsAtIndexPaths:ins withRowAnimation:UITableViewRowAnimationFade];
      }
    } completion:^(BOOL f) { for (NSIndexPath *p in self->_table.indexPathsForVisibleRows) [self fill:[self->_table cellForRowAtIndexPath:p] at:p]; }];
  });
}
- (void)save:(NSDictionary *)d {
  [_spin startAnimating];
  _table.userInteractionEnabled = NO; // some changes restart the proxy engine
  Call(@"POST", @"/settings", d, ^(id j, NSString *e) {
    [self->_spin stopAnimating]; self->_table.userInteractionEnabled = YES;
    if (e) Alert(@"Couldn't change that", [Cap(e) stringByAppendingString:@"."]);
    [self load];
  });
}

static NSDictionary *Row(NSString *kind, NSString *title, NSString *key, NSString *icon, uint32_t color, id extra) { return @{@"kind" : kind, @"t" : title, @"k" : key, @"i" : icon, @"c" : @(color), @"x" : extra ?: @""}; }
- (void)build {
  NSArray *acts = @[ @[ @"Off", @"off" ], @[ @"Random proxy", @"random" ], @[ @"Next proxy", @"next" ], @[ @"Previous proxy", @"previous" ], @[ @"Fastest of 10", @"fastest" ] ];
  NSArray *mins = @[ @[ @"Off", @0 ], @[ @"Every minute", @1 ], @[ @"Every 5 minutes", @5 ], @[ @"Every 10 minutes", @10 ], @[ @"Every 15 minutes", @15 ], @[ @"Every 30 minutes", @30 ], @[ @"Every hour", @60 ], @[ @"Every 6 hours", @360 ] ];
  BOOL vol = ![_s[@"vol_up"] isEqual:@"off"] || ![_s[@"vol_down"] isEqual:@"off"], api = [_s[@"api"] boolValue], fake = [_s[@"fakeip"] boolValue];
  uint32_t green = 0x1FA971, blue = 0x2F7FD6, purple = 0x7E5BD6, orange = 0xDB7A2B, pink = 0xC8487A, gray = 0x59696A, teal = 0x1593A0;
  NSMutableArray *v = [@[ Row(@"pick", @"Volume up twice", @"vol_up", @"speaker.wave.3.fill", green, acts), Row(@"pick", @"Volume down twice", @"vol_down", @"speaker.wave.1.fill", green, acts) ] mutableCopy];
  if (vol) [v addObjectsFromArray:@[ Row(@"pick", @"Press speed", @"press_ms", @"timer", teal, @[ @[ @"Fast", @300 ], @[ @"Normal", @450 ], @[ @"Slow", @700 ] ]), Row(@"switch", @"Put the volume back", @"keep_volume", @"arrow.uturn.backward", teal, nil), Row(@"switch", @"Vibrate", @"buzz", @"iphone.radiowaves.left.and.right", teal, nil), Row(@"switch", @"Show a banner", @"banner", @"bell.badge.fill", teal, nil) ]];
  NSMutableArray *r = [@[ Row(@"pick", @"Switch on a timer", @"rotate_min", @"clock.arrow.2.circlepath", orange, mins) ] mutableCopy];
  if ([_s[@"rotate_min"] intValue]) [r addObject:Row(@"pick", @"Timer picks", @"rotate_mode", @"shuffle", orange, @[ @[ @"A random proxy", @"random" ], @[ @"The next proxy", @"next" ] ])];
  [r addObjectsFromArray:@[ Row(@"switch", @"Replace dead proxies", @"failover", @"cross.case.fill", pink, nil), Row(@"switch", @"Only use favorites", @"fav_only", @"star.fill", 0xCF9A1C, nil), Row(@"switch", @"Close connections on switch", @"cut_conns", @"scissors", pink, nil), Row(@"pick", @"Give up connecting after", @"connect_s", @"hourglass", gray, @[ @[ @"5 seconds", @5 ], @[ @"10 seconds", @10 ], @[ @"20 seconds", @20 ], @[ @"30 seconds", @30 ] ]) ]];
  NSMutableArray *a = [@[ Row(@"switch", @"Control from this Wi-Fi", @"api", @"wifi", blue, nil) ] mutableCopy];
  if (api) [a addObjectsFromArray:@[ Row(@"copy", @"Address", @"addr", @"link", blue, nil), Row(@"switch", @"Web remote", @"dash", @"desktopcomputer", purple, nil) ]];
  if (api && [_s[@"dash"] boolValue]) [a addObject:Row(@"remote", @"Open the web remote", @"remote", @"qrcode", purple, nil)];
  [a addObjectsFromArray:@[ Row(@"number", @"Port", @"api_port", @"number", gray, nil), Row(@"secret", @"Secret", @"secret", @"key.fill", 0xCF9A1C, nil) ]];
  if (api) [a addObject:Row(@"text", @"Other dashboard sites", @"origins", @"globe", gray, @"http://example.com")];
  NSMutableArray *sh = [@[ Row(@"switch", @"Share the proxy", @"share", @"personalhotspot", green, nil) ] mutableCopy];
  if ([_s[@"share"] boolValue]) [sh addObjectsFromArray:@[ Row(@"copyshare", @"Address", @"share_addr", @"link", green, nil), Row(@"number", @"Port", @"share_port", @"number", gray, nil), Row(@"text", @"Password", @"share_pass", @"lock.fill", gray, @"Password") ]];
  [sh addObjectsFromArray:@[ Row(@"switch", @"Reach devices on this Wi-Fi", @"lan", @"printer.fill", blue, nil), Row(@"switch", @"Allow SSH", @"ssh", @"terminal.fill", gray, nil) ]];
  NSMutableArray *d = [@[ Row(@"switch", @"Look up names at the proxy", @"fakeip", @"eye.slash.fill", green, nil), Row(@"pick", @"DNS server", @"dns", @"server.rack", blue, @[ @[ @"Cloudflare", @"cloudflare" ], @[ @"Google", @"google" ], @[ @"Quad9", @"quad9" ], @[ @"AdGuard", @"adguard" ], @[ @"Custom", @"custom" ] ]) ] mutableCopy];
  if ([_s[@"dns"] isEqual:@"custom"] || [_s[@"dns_custom"] length]) [d addObject:Row(@"text", @"Custom DNS server", @"dns_custom", @"pencil", gray, @"9.9.9.9 or dns.example.com")];
  [d addObjectsFromArray:@[ Row(@"pick", @"Find proxy server with", @"boot", @"magnifyingglass", gray, @[ @[ @"Cloudflare", @"cloudflare" ], @[ @"Google", @"google" ] ]), Row(@"sites", @"Blocked sites", @"blocked", @"hand.raised.fill", pink, nil) ]];
  _sections = @[
    @[ @"Volume buttons", v, @"Press the button exactly twice. More presses just change the volume. Works from any app and with the phone locked, while protection is on." ],
    @[ @"Switching", r, @"Replace dead proxies checks the current one every 30 seconds and moves to a working one if it stops answering." ],
    @[ @"Clash API", a, api ? @"Switch proxies from a computer on the same Wi-Fi, with the web remote or any program that supports the Clash API. The selector is called PROXY." : @"Other devices can't control Bounce." ],
    @[ @"Local network", sh, [_s[@"share"] boolValue] ? @"Other devices can use this phone as an HTTP or SOCKS5 proxy. The user name is bounce." : @"Sharing lets other devices use this phone as a proxy. Printers, AirPlay and other local devices stay blocked unless you allow them." ],
    @[ @"DNS", d, fake ? @"Names are looked up by the proxy, so the DNS server is rarely needed. To use a filtering server such as AdGuard, turn that off. Either way, lookups go through the proxy. Only your proxy company's own address is looked up directly." : @"Names are looked up by this server, through the proxy. Only your proxy company's own address is looked up directly." ],
    @[ @"Advanced", @[ Row(@"switch", @"Turn on after a restart", @"start_on", @"power", green, nil), Row(@"switch", @"Look up IP and city", @"show_ip", @"mappin.and.ellipse", orange, nil), Row(@"switch", @"Show which app connects", @"apps", @"app.badge.fill", purple, nil), Row(@"text", @"Speed test address", @"test_url", @"speedometer", blue, @"https://"), Row(@"pick", @"Speed test timeout", @"test_ms", @"timer", blue, @[ @[ @"3 seconds", @3000 ], @[ @"5 seconds", @5000 ], @[ @"8 seconds", @8000 ], @[ @"15 seconds", @15000 ] ]),
                        Row(@"pick", @"Packet size (MTU)", @"mtu", @"shippingbox.fill", gray, @[ @[ @"1280", @1280 ], @[ @"1400", @1400 ], @[ @"1500", @1500 ], @[ @"4000", @4000 ], @[ @"9000", @9000 ] ]), Row(@"pick", @"Engine log", @"log_level", @"doc.text.fill", gray, @[ @[ @"Errors", @"error" ], @[ @"Warnings", @"warn" ], @[ @"Info", @"info" ], @[ @"Everything", @"debug" ] ]) ],
       @"After a restart, protection starts once you jailbreak again. The IP on the Home screen comes from ip-api.com, asked through the proxy while protection is on and directly while it is off. Info and Everything write the sites you visit to a log on this phone." ],
    @[ @"Help", @[ Row(@"formats", @"Proxy list formats", @"formats", @"list.bullet.rectangle", blue, nil), Row(@"report", @"Report a problem", @"report", @"ladybug.fill", pink, nil), Row(@"site", @"Bounce on GitHub", @"site", @"chevron.left.slash.chevron.right", gray, nil) ], @"A report has your settings and the end of the logs, without addresses, site names, proxies or passwords. You see it before you send it." ],
    @[ @"", @[ Row(@"reset", @"Reset all settings", @"reset", @"arrow.counterclockwise", 0xC23B3B, nil) ], [NSString stringWithFormat:@"Bounce %@\nEngine: %@, a modified build of sing-box used under the GPL v3.", NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"], [_all[@"core"] length] ? [_all[@"core"] stringByReplacingOccurrencesOfString:@"sing-box " withString:@""] : @"not started yet"] ],
  ];
}
- (NSString *)host { return [_all[@"lan"] length] ? _all[@"lan"] : @"no Wi-Fi"; }
- (NSString *)addr { return [NSString stringWithFormat:@"http://%@:%@", [self host], _s[@"api_port"]]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _sections.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [_sections[s][1] count]; }
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s { UIView *v = [UIView new]; UILabel *l = Text(_sections[s][0], Round(18, UIFontWeightBold), kText); Pin(l, v, UIEdgeInsetsMake(18, 6, 8, 6)); return v; }
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s { UIView *v = [UIView new]; Pin(Text(_sections[s][2], Round(13, UIFontWeightMedium), Hex(0xFFFFFF, .45)), v, UIEdgeInsetsMake(8, 6, 2, 6)); return v; }
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { return [_sections[s][0] length] ? 50 : 20; }
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s { return ceil([_sections[s][2] boundingRectWithSize:CGSizeMake(t.bounds.size.width - 2 * MAX(20, t.layoutMargins.left) - 14, 1000) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName : Round(13, UIFontWeightMedium)} context:nil].size.height) + 14; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
  UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"c"];
  if (!c) {
    c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    c.backgroundColor = kCard;
    c.selectedBackgroundView = [UIView new]; c.selectedBackgroundView.backgroundColor = Hex(0xFFFFFF, .06);
    UIImageView *i = [UIImageView new]; i.tag = 1; i.contentMode = UIViewContentModeCenter; i.tintColor = kText; i.layer.cornerRadius = 9; i.layer.cornerCurve = kCACornerCurveContinuous;
    [i.widthAnchor constraintEqualToConstant:32].active = YES; [i.heightAnchor constraintEqualToConstant:32].active = YES;
    UILabel *l = Text(@"", Round(16, UIFontWeightMedium), kText); l.tag = 2; l.numberOfLines = 1; l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = .8; [l setContentCompressionResistancePriority:760 forAxis:0]; [l setContentHuggingPriority:760 forAxis:0];
    UILabel *v = Text(@"", Round(15, UIFontWeightMedium), kDim); v.tag = 3; v.numberOfLines = 1; v.textAlignment = NSTextAlignmentRight; v.lineBreakMode = NSLineBreakByTruncatingMiddle;
    UISwitch *w = [UISwitch new]; w.tag = 4; w.onTintColor = Hex(0x23C47E, 1); [w addTarget:self action:@selector(flip:) forControlEvents:UIControlEventValueChanged];
    UIImageView *a = [[UIImageView alloc] initWithImage:nil]; a.tag = 5; a.tintColor = kFaint; [a setContentHuggingPriority:1000 forAxis:0]; [a setContentCompressionResistancePriority:1000 forAxis:0];
    Pin(Stack(NO, 12, @[ i, l, v, w, a ]), c.contentView, UIEdgeInsetsMake(0, 14, 0, 14));
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom]; b.tag = 6; b.showsMenuAsPrimaryAction = YES; Pin(b, c.contentView, UIEdgeInsetsZero);
  }
  [self fill:c at:p];
  return c;
}
- (void)fill:(UITableViewCell *)c at:(NSIndexPath *)p {
  if (!c || p.section >= (NSInteger)_sections.count || p.row >= (NSInteger)[_sections[p.section][1] count]) return;
  NSDictionary *r = _sections[p.section][1][p.row];
  NSString *kind = r[@"kind"], *k = r[@"k"];
  id val = _s[k];
  UIImageView *i = [c.contentView viewWithTag:1], *a = [c.contentView viewWithTag:5]; UILabel *l = [c.contentView viewWithTag:2], *v = [c.contentView viewWithTag:3]; UISwitch *w = [c.contentView viewWithTag:4]; UIButton *b = [c.contentView viewWithTag:6];
  i.image = Sym(r[@"i"], 15, UIImageSymbolWeightSemibold) ?: Sym(@"circle.fill", 10, UIImageSymbolWeightSemibold); i.backgroundColor = Hex([r[@"c"] unsignedIntValue], 1);
  l.text = r[@"t"]; l.textColor = [kind isEqual:@"reset"] ? kRed : kText;
  BOOL sw = [kind isEqual:@"switch"], pick = [kind isEqual:@"pick"];
  w.hidden = !sw; b.hidden = !pick; a.hidden = sw || [kind isEqual:@"reset"];
  c.selectionStyle = sw ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
  a.image = Sym(pick ? @"chevron.up.chevron.down" : [kind hasPrefix:@"copy"] ? @"doc.on.doc" : @"chevron.right", 12, UIImageSymbolWeightSemibold);
  if (sw) { if (w.on != [val boolValue]) [w setOn:[val boolValue] animated:c.window != nil]; w.accessibilityIdentifier = k; w.accessibilityLabel = r[@"t"]; }
  NSString *s = [val isKindOfClass:NSString.class] ? val : [val description];
  if (pick) {
    NSMutableArray *m = [NSMutableArray new];
    for (NSArray *o in r[@"x"]) {
      BOOL on = [o[1] isEqual:val];
      if (on) s = o[0];
      UIAction *x = [UIAction actionWithTitle:o[0] image:nil identifier:nil handler:^(id z) { [self choose:o[1] for:k]; }];
      x.state = on ? UIMenuElementStateOn : UIMenuElementStateOff;
      [m addObject:x];
    }
    b.menu = [UIMenu menuWithTitle:@"" children:m];
    b.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", r[@"t"], s];
  }
  if ([k isEqual:@"addr"]) s = [self addr];
  if ([k isEqual:@"share_addr"]) s = [NSString stringWithFormat:@"%@:%@", [self host], _s[@"share_port"]];
  if ([k isEqual:@"secret"]) s = @"••••••••";
  if ([k isEqual:@"blocked"]) { NSUInteger n = [s componentsSeparatedByString:@" "].count; s = [val length] ? [NSString stringWithFormat:@"%lu", (unsigned long)n] : @"None"; }
  if ([k isEqual:@"origins"] && ![val length]) s = @"None";
  if (sw || [@[ @"remote", @"reset", @"formats", @"report", @"site" ] containsObject:k]) s = @"";
  if (!v.window || !v.text.length || [v.text isEqual:s]) v.text = s; else [UIView transitionWithView:v duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ v.text = s; } completion:nil];
}

- (void)choose:(id)v for:(NSString *)k {
  Tick();
  if ([k isEqual:@"dns"] && [v isEqual:@"custom"] && ![_s[@"dns_custom"] length]) [self edit:@"Custom DNS server" key:@"dns_custom" hint:@"9.9.9.9 or dns.example.com" number:NO also:@{@"dns" : @"custom"}];
  else [self save:@{k : v}];
}
- (void)flip:(UISwitch *)w {
  NSString *k = w.accessibilityIdentifier;
  if ([k isEqual:@"banner"] && w.on) {
    [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert completionHandler:^(BOOL ok, NSError *e) {
      dispatch_async(dispatch_get_main_queue(), ^{ if (ok) { [self save:@{k : @YES}]; return; } [w setOn:NO animated:YES]; Alert(@"Notifications are off", @"Turn them on for Bounce in the iOS Settings app, then try again."); });
    }];
    return;
  }
  [self save:@{k : @(w.on)}];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
  [t deselectRowAtIndexPath:p animated:YES];
  NSDictionary *r = _sections[p.section][1][p.row];
  NSString *kind = r[@"kind"], *k = r[@"k"];
  if ([kind isEqual:@"copy"]) { UIPasteboard.generalPasteboard.string = [self addr]; Tick(); Toast(@"doc.on.doc.fill", @"Address copied", kMint); }
  else if ([kind isEqual:@"copyshare"]) { UIPasteboard.generalPasteboard.string = [NSString stringWithFormat:@"http://bounce:%@@%@:%@", _s[@"share_pass"], [self host], _s[@"share_port"]]; Tick(); Toast(@"doc.on.doc.fill", @"Copied, with the password", kMint); }
  else if ([kind isEqual:@"secret"]) [self secret];
  else if ([kind isEqual:@"remote"]) [self remote];
  else if ([kind isEqual:@"sites"]) [self sites];
  else if ([kind isEqual:@"formats"]) { AddVC *a = [AddVC new]; a.done = ^(NSDictionary *j) { Toast(@"checkmark.circle.fill", [NSString stringWithFormat:@"Added %@ proxies", j[@"count"]], kMint); }; [TopVC() presentViewController:a animated:YES completion:nil]; }
  else if ([kind isEqual:@"report"]) [self report];
  else if ([kind isEqual:@"site"]) [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://github.com/jaycomma/bounce"] options:@{} completionHandler:nil];
  else if ([kind isEqual:@"number"]) [self edit:r[@"t"] key:k hint:@"9090" number:YES also:nil];
  else if ([kind isEqual:@"text"]) [self edit:r[@"t"] key:k hint:r[@"x"] number:NO also:nil];
  else if ([kind isEqual:@"reset"]) Confirm(@"Reset all settings?", @"Your lists, favorites and Clash secret stay.", @"Reset", YES, ^{ Call(@"POST", @"/reset", nil, ^(id j, NSString *e) { if (e) Alert(@"Couldn't reset", Cap(e)); else Toast(@"checkmark.circle.fill", @"Settings reset", kMint); [self load]; }); });
}
- (void)edit:(NSString *)title key:(NSString *)k hint:(NSString *)hint number:(BOOL)num also:(NSDictionary *)also {
  Ask(title, [k isEqual:@"origins"] ? @"Web dashboards on these addresses may control Bounce from a browser. Separate several with spaces." : nil, [_s[k] description], hint, @"Save", num ? UIKeyboardTypeNumberPad : UIKeyboardTypeURL, ^(NSString *v) {
    NSMutableDictionary *d = [also ?: @{} mutableCopy];
    d[k] = num ? @(v.integerValue) : v;
    [self save:d];
  });
}
- (void)secret {
  void (^set)(NSString *) = ^(NSString *s) {
    [self->_spin startAnimating];
    Call(@"POST", @"/secret", @{@"secret" : s}, ^(id j, NSString *e) { [self->_spin stopAnimating]; if (e) Alert(@"Couldn't change it", Cap(e)); else Toast(@"key.fill", @"Secret changed", kMint); [self load]; });
  };
  UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Clash API secret" message:@"Anyone on your Wi-Fi with this secret can switch your proxy." preferredStyle:UIAlertControllerStyleActionSheet];
  [a addAction:[UIAlertAction actionWithTitle:@"Copy" style:UIAlertActionStyleDefault handler:^(id z) { UIPasteboard.generalPasteboard.string = self->_all[@"secret"]; Tick(); Toast(@"doc.on.doc.fill", @"Secret copied", kMint); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Set my own" style:UIAlertActionStyleDefault handler:^(id z) { Ask(@"New secret", @"At least 8 characters, no spaces.", @"", @"", @"Save", UIKeyboardTypeASCIICapable, ^(NSString *s) { set(s.length ? s : @" "); }); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Make a new random one" style:UIAlertActionStyleDefault handler:^(id z) { set(@""); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
  [TopVC() presentViewController:a animated:YES completion:nil];
}
- (void)remote {
  NSString *u = [NSString stringWithFormat:@"%@/ui/#%@", [self addr], [_all[@"secret"] stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.alphanumericCharacterSet]];
  unsigned char m[37 * 37], *q = m;
  int n = QRMake(u.UTF8String, m);
  UIImageView *v = [UIImageView new];
  if (n) v.image = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(n * 8, n * 8)] imageWithActions:^(UIGraphicsImageRendererContext *c) {
    [kInk setFill];
    for (int i = 0; i < n * n; i++) if (q[i]) [c fillRect:CGRectMake(i % n * 8, i / n * 8, 8, 8)];
  }];
  v.isAccessibilityElement = YES; v.accessibilityLabel = @"QR code for the web remote";
  v.contentMode = UIViewContentModeScaleAspectFit; [v.heightAnchor constraintEqualToConstant:210].active = YES;
  UIView *white = [UIView new]; white.backgroundColor = kText; white.layer.cornerRadius = 24; white.layer.cornerCurve = kCACornerCurveContinuous; Pin(v, white, UIEdgeInsetsMake(18, 18, 18, 18));
  white.hidden = !n; // a very long secret does not fit
  Press *c = [Press title:@"Copy link" icon:@"doc.on.doc" tap:^{ UIPasteboard.generalPasteboard.string = u; Tick(); }]; [c.heightAnchor constraintEqualToConstant:54].active = YES;
  Sheet *s = [Sheet new];
  s.title = @"Web remote";
  s.content = Stack(YES, 16, @[ Text(@"Scan this with another device on the same Wi-Fi, or paste the link in a browser on your computer. It works while protection is on. The link signs in by itself, so don't share it.", Round(15, UIFontWeightMedium), kDim), white, Text([[self addr] stringByAppendingString:@"/ui/"], Round(16, UIFontWeightSemibold), kText), c ]);
  [TopVC() presentViewController:s animated:YES completion:nil];
}
- (void)report {
  Call(@"GET", @"/report", nil, ^(id j, NSString *e) {
    struct utsname u; uname(&u);
    UITextView *t = [UITextView new];
    t.text = [NSString stringWithFormat:@"Bounce %@, %s, iOS %@\n%@", NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"], u.machine, UIDevice.currentDevice.systemVersion, e ?: j[@"text"]];
    t.editable = NO; t.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular]; t.textColor = Hex(0xFFFFFF, .8); t.backgroundColor = kCard; t.layer.cornerRadius = 20; t.layer.cornerCurve = kCACornerCurveContinuous; t.textContainerInset = UIEdgeInsetsMake(14, 10, 14, 10); t.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    [t.heightAnchor constraintEqualToConstant:300].active = YES;
    Press *c = [Press title:@"Copy and open GitHub" icon:@"doc.on.doc" tap:^{ UIPasteboard.generalPasteboard.string = t.text; Tick(); [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://github.com/jaycomma/bounce/issues/new"] options:@{} completionHandler:nil]; }]; [c.heightAnchor constraintEqualToConstant:54].active = YES;
    Sheet *s = [Sheet new];
    s.title = @"Report a problem";
    s.content = Stack(YES, 14, @[ Text(@"Paste this into a new issue and add your jailbreak and what you tapped before it went wrong. Issues are public, so have a look at it first.", Round(15, UIFontWeightMedium), kDim), t, c ]);
    [TopVC() presentViewController:s animated:YES completion:nil];
  });
}
- (void)sites {
  UITextView *t = [UITextView new];
  t.text = [_s[@"blocked"] stringByReplacingOccurrencesOfString:@" " withString:@"\n"]; t.font = Round(16, UIFontWeightMedium); t.textColor = kText; t.tintColor = kMint; t.backgroundColor = kCard; t.layer.cornerRadius = 20; t.layer.cornerCurve = kCACornerCurveContinuous; t.textContainerInset = UIEdgeInsetsMake(16, 12, 16, 12); t.autocapitalizationType = UITextAutocapitalizationTypeNone; t.autocorrectionType = UITextAutocorrectionTypeNo; t.keyboardType = UIKeyboardTypeURL; t.keyboardAppearance = UIKeyboardAppearanceDark;
  [t.heightAnchor constraintEqualToConstant:220].active = YES;
  Sheet *s = [Sheet new];
  s.title = @"Blocked sites"; s.button = @"Save";
  s.content = Stack(YES, 14, @[ Text(@"One site per line, such as example.com. Its subdomains are blocked too, in every app, while protection is on.", Round(15, UIFontWeightMedium), kDim), t ]);
  __weak UITextView *w = t;
  s.done = ^{ [self save:@{@"blocked" : w.text ?: t.text ?: @""}]; };
  [TopVC() presentViewController:s animated:YES completion:nil];
}
@end
