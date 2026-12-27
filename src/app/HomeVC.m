#import "Common.h"

// One page, no scrolling: address, cricket, and the controls within reach of the thumb.
@implementation HomeVC {
  Orb *_orb; Roll *_ip; Spark *_spark; UIStackView *_all;
  UILabel *_sees, *_state, *_sub, *_city, *_proxy, *_list, *_down, *_up, *_conns, *_time, *_warn;
  UIImageView *_star; UIView *_warnCard, *_leakBar; UIStackView *_traffic; Press *_leak;
  NSArray<Press *> *_steps; NSArray<NSLayoutConstraint *> *_tall, *_wide; NSLayoutConstraint *_least; UIView *_head, *_card;
  NSTimer *_tm, *_count; NSDictionary *_st, *_real; NSString *_probed, *_shown, *_hold; BOOL _failed, _busy, _entered, _asking; NSInteger _dir; long long _ld, _lu; CFTimeInterval _lt; int _n, _op;
}
- (UIView *)stat:(NSString *)t icon:(NSString *)i color:(UIColor *)c value:(UILabel *__strong *)v {
  UIImageView *im = [[UIImageView alloc] initWithImage:Sym(i, 10, UIImageSymbolWeightBold)];
  im.tintColor = c; im.contentMode = UIViewContentModeCenter; [im setContentHuggingPriority:1000 forAxis:0];
  *v = Text(@"0 B/s", Round(16, UIFontWeightBold), kText);
  (*v).numberOfLines = 1; (*v).adjustsFontSizeToFitWidth = YES; (*v).minimumScaleFactor = .7;
  return Stack(YES, 1, @[ Stack(NO, 4, @[ im, Text(t, Round(12, UIFontWeightSemibold), kDim) ]), *v ]);
}
- (void)viewDidLoad {
  [super viewDidLoad];
  __weak HomeVC *w = self;
  // header
  _leak = [Press title:@"Leak check" icon:@"checkmark.shield.fill" tap:^{ [w leak]; }];
  _leak.label.font = Round(14, UIFontWeightSemibold); _leak.layer.cornerRadius = 18; _leak.clipsToBounds = YES; [_leak.heightAnchor constraintEqualToConstant:36].active = YES;
  _leakBar = [UIView new]; _leakBar.backgroundColor = Hex(0x3DF09A, .28); _leakBar.userInteractionEnabled = NO; [_leak insertSubview:_leakBar atIndex:0];
  UIStackView *head = Stack(NO, 10, @[ Text(@"Bounce", Round(30, UIFontWeightHeavy), kText), [UIView new], _leak ]);
  // address
  _sees = Text(@" ", Round(13, UIFontWeightSemibold), kDim); _city = Text(@" ", Round(15, UIFontWeightMedium), kDim);
  _sees.textAlignment = _city.textAlignment = NSTextAlignmentCenter; _city.numberOfLines = 1; _city.adjustsFontSizeToFitWidth = YES; _city.minimumScaleFactor = .75;
  _ip = [Roll new]; _ip.font = Round(38, UIFontWeightBold); _ip.centered = YES;
  _ip.userInteractionEnabled = YES; [_ip addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(copyIP)]]; _ip.accessibilityHint = @"Tap to copy";
  UIStackView *net = Stack(YES, 1, @[ _sees, _ip, _city ]);
  // cricket
  _orb = [Orb new];
  [_orb addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
  _state = Text(@" ", Round(25, UIFontWeightBold), kText); _sub = Text(@" ", Round(15, UIFontWeightMedium), kDim);
  _state.textAlignment = _sub.textAlignment = NSTextAlignmentCenter;
  UIStackView *mid = Stack(YES, 3, @[ _orb, _state, _sub ]);
  mid.alignment = UIStackViewAlignmentCenter; [mid setCustomSpacing:12 afterView:_orb];
  // warning
  _warn = Text(@"", Round(14, UIFontWeightSemibold), kAmber);
  _warnCard = [[Card alloc] initWith:_warn pad:UIEdgeInsetsMake(12, 16, 12, 16)]; _warnCard.hidden = YES;
  // proxy in use and traffic
  _proxy = Text(@"None", Round(18, UIFontWeightSemibold), kText); _proxy.numberOfLines = 1;
  _list = Text(@"", Round(13, UIFontWeightMedium), kDim); _list.numberOfLines = 1;
  _star = [[UIImageView alloc] initWithImage:Sym(@"star", 19, UIImageSymbolWeightSemibold)]; _star.contentMode = UIViewContentModeCenter; _star.userInteractionEnabled = YES; _star.isAccessibilityElement = YES; _star.accessibilityLabel = @"Favorite"; _star.accessibilityTraits = UIAccessibilityTraitButton;
  [_star.widthAnchor constraintEqualToConstant:44].active = YES; [_star.heightAnchor constraintEqualToConstant:44].active = YES;
  [_star addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(fav)]];
  UIStackView *names = Stack(YES, 0, @[ _proxy, _list ]); names.clipsToBounds = YES;
  [names addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(pick)]];
  UIStackView *who = Stack(NO, 8, @[ names, _star ]); who.layoutMarginsRelativeArrangement = YES; who.layoutMargins = UIEdgeInsetsMake(0, 18, 0, 8);
  UILabel *a, *b, *c, *d;
  UIStackView *row = Stack(NO, 6, @[ [self stat:@"Down" icon:@"arrow.down" color:kMint value:&a], [self stat:@"Up" icon:@"arrow.up" color:Hex(0x5CC8FF, 1) value:&b], [self stat:@"Open" icon:@"link" color:kAmber value:&c], [self stat:@"On for" icon:@"clock.fill" color:kDim value:&d] ]);
  _down = a; _up = b; _conns = c; _time = d; row.distribution = UIStackViewDistributionFillEqually; row.layoutMarginsRelativeArrangement = YES; row.layoutMargins = UIEdgeInsetsMake(0, 18, 0, 10);
  _spark = [Spark new]; [_spark.heightAnchor constraintEqualToConstant:38].active = YES;
  _traffic = Stack(YES, 6, @[ row, _spark ]); _traffic.alpha = .35;
  [_traffic addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(activity)]];
  Card *card = [[Card alloc] initWith:nil pad:UIEdgeInsetsZero]; card.clipsToBounds = YES;
  Pin(Stack(YES, 8, @[ who, _traffic ]), card, UIEdgeInsetsMake(9, 0, 0, 0));
  // switcher
  Press *pv = [Press title:nil icon:@"backward.fill" tap:^{ [w step:@"/previous"]; }], *rn = [Press title:@"Random" icon:@"shuffle" tap:^{ [w step:@"/random"]; }], *nx = [Press title:nil icon:@"forward.fill" tap:^{ [w step:@"/next"]; }], *fa = [Press title:nil icon:@"hare.fill" tap:^{ [w step:@"/fastest"]; }];
  pv.accessibilityLabel = @"Previous proxy"; nx.accessibilityLabel = @"Next proxy"; fa.accessibilityLabel = @"Fastest of 10";
  pv.kick = KickLeft; nx.kick = fa.kick = KickRight; rn.kick = KickSpin; rn.primary = YES;
  _steps = @[ pv, rn, nx, fa ];
  UIStackView *sw = Stack(NO, 10, _steps);
  NSMutableArray *tall = [NSMutableArray new], *wide = [NSMutableArray new]; _tall = tall; _wide = wide;
  for (Press *p in _steps) { NSLayoutConstraint *c = [p.heightAnchor constraintEqualToConstant:58]; c.active = YES; [tall addObject:c]; if (p != rn) { c = [p.widthAnchor constraintEqualToConstant:62]; c.active = YES; [wide addObject:c]; } }

  // The two gaps share whatever height is left over. On small phones the cricket shrinks first.
  UIView *g1 = [UIView new], *g2 = [UIView new];
  _all = Stack(YES, 0, @[ head, net, g1, mid, g2, _warnCard, card, sw ]);
  _head = head; _card = card; _least = [_orb.heightAnchor constraintGreaterThanOrEqualToConstant:112];
  [_all setCustomSpacing:14 afterView:head]; [_all setCustomSpacing:10 afterView:_warnCard]; [_all setCustomSpacing:12 afterView:card];
  UIScrollView *sv = [UIScrollView new];
  sv.showsVerticalScrollIndicator = NO; sv.delaysContentTouches = NO; sv.contentInset = UIEdgeInsetsMake(0, 0, 84, 0); sv.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAlways;
  FadeBox *fb = [[FadeBox alloc] initWith:sv]; fb.top = 44; fb.low = 114;
  Pin(fb, self.view, UIEdgeInsetsZero);
  _all.translatesAutoresizingMaskIntoConstraints = NO; [sv addSubview:_all];
  UILayoutGuide *g = sv.contentLayoutGuide;
  NSLayoutConstraint *fill = [_all.heightAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.heightAnchor constant:-92], *big = [_orb.heightAnchor constraintEqualToConstant:216];
  fill.priority = 740; big.priority = 700;
  for (UIView *v in @[ net, mid, card, head ]) [v setContentCompressionResistancePriority:1000 forAxis:1];
  [NSLayoutConstraint activateConstraints:@[ [_all.topAnchor constraintEqualToAnchor:g.topAnchor constant:8], [_all.bottomAnchor constraintEqualToAnchor:g.bottomAnchor], [_all.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [_all.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18], [_all.widthAnchor constraintEqualToAnchor:sv.frameLayoutGuide.widthAnchor constant:-36],
    [_orb.widthAnchor constraintEqualToAnchor:_orb.heightAnchor], _least, [g1.heightAnchor constraintEqualToAnchor:g2.heightAnchor], [g1.heightAnchor constraintGreaterThanOrEqualToConstant:8], fill, big ]];
  [self render];
}
// iPhone SE, 1st generation: no graph and tighter spacing, so it still fits one page.
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGFloat h = self.view.safeAreaLayoutGuide.layoutFrame.size.height;
  BOOL tiny = h > 0 && h < 560;
  if (!h || tiny == _spark.hidden) return;
  _spark.hidden = tiny; _least.constant = tiny ? 90 : 112;
  _traffic.layoutMarginsRelativeArrangement = YES; _traffic.layoutMargins = UIEdgeInsetsMake(0, 0, tiny ? 12 : 0, 0);
  for (NSLayoutConstraint *c in _tall) c.constant = tiny ? 50 : 58;
  for (NSLayoutConstraint *c in _wide) c.constant = tiny ? 48 : 62;
  [_all setCustomSpacing:tiny ? 4 : 14 afterView:_head]; [_all setCustomSpacing:tiny ? 8 : 12 afterView:_card];
}
- (void)appear {
  [super appear];
  _probed = nil; _lt = 0; _real = nil;
  if (!_entered && self.view.window && !UIAccessibilityIsReduceMotionEnabled()) { // everything slides in, one after the other
    _entered = YES;
    [_all.arrangedSubviews enumerateObjectsUsingBlock:^(UIView *v, NSUInteger i, BOOL *s) { v.alpha = 0; v.transform = CGAffineTransformMakeTranslation(0, 44); Spring(.75, .05 * i, .78, ^{ v.alpha = 1; v.transform = CGAffineTransformIdentity; }, nil); }];
  }
  [self poll];
  _tm = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(poll) userInfo:nil repeats:YES];
}
- (void)vanish { [super vanish]; [_tm invalidate]; _tm = nil; }

// While something is being turned on or off, the screen keeps showing where it is going.
- (void)take:(NSDictionary *)j {
  if (_hold) { NSMutableDictionary *m = [j mutableCopy]; m[@"phase"] = _hold; j = m; }
  _st = j;
  [self render];
}
- (void)poll {
  Call(@"GET", @"/status", nil, ^(id j, NSString *e) { [self take:e ? @{@"phase" : @"down"} : j]; [self probe]; });
  if ([_st[@"phase"] isEqual:@"protected"]) Call(@"GET", @"/connections", nil, ^(id j, NSString *e) { if (!e) [self traffic:j]; });
}
- (void)traffic:(NSDictionary *)j {
  if (_orb.mode != OrbOn) return;
  long long d = [j[@"down"] longLongValue], u = [j[@"up"] longLongValue];
  CFTimeInterval t = CACurrentMediaTime(), dt = t - _lt;
  if (_lt && dt > .2 && d >= _ld && u >= _lu) {
    double a = (d - _ld) / dt, b = (u - _lu) / dt;
    [_spark push:a up:b];
    _down.text = [Bytes(a) stringByAppendingString:@"/s"]; _up.text = [Bytes(b) stringByAppendingString:@"/s"];
  }
  _ld = d; _lu = u; _lt = t;
  _conns.text = [NSString stringWithFormat:@"%lu", (unsigned long)[j[@"list"] count]];
}
- (void)probe { // look up what websites see: once per proxy, or once while protection is off
  if (![_st[@"show_ip"] boolValue] || _hold) return;
  if ([_st[@"phase"] isEqual:@"off"]) {
    NSString *l = _st[@"local"] ?: @"";
    if (_asking || !l.length || [_real[@"for"] isEqual:l]) return;
    _asking = YES;
    Call(@"POST", @"/realip", nil, ^(id j, NSString *e) { self->_asking = NO; self->_real = @{@"for" : l, @"ip" : e ? @"" : j[@"ip"], @"city" : e ? @"" : j[@"city"]}; [self render]; });
    return;
  }
  if (![_st[@"phase"] isEqual:@"protected"] || [_st[@"exit_ip"] length]) return;
  NSString *k = [NSString stringWithFormat:@"%@/%@", _st[@"group"], _st[@"proxy"]];
  if ([k isEqual:_probed]) return;
  _probed = k; _failed = NO;
  Call(@"POST", @"/exitip", nil, ^(id j, NSString *e) { if ([k isEqual:self->_probed]) { self->_failed = e != nil; [self poll]; } });
}
- (void)render {
  NSString *p = _st[@"phase"] ?: @"", *ip = _st[@"exit_ip"] ?: @"", *w = _st[@"warning"] ?: @"", *title = @" ", *sub = @" ";
  if ([p isEqual:@"stopping"]) p = @"off";
  BOOL on = [p isEqual:@"protected"], off = [p isEqual:@"off"], has = [_st[@"count"] intValue] > 0, show = [_st[@"show_ip"] boolValue];
  OrbState m = OrbOff;
  UIColor *a = Hex(0x4A6A60, 1), *b = Hex(0x23404A, 1);
  if (on) { m = OrbOn; a = kMint; b = Hex(0x12A5C9, 1); title = @"Protected"; sub = @"All traffic goes through your proxy"; }
  else if ([p isEqual:@"starting"]) { m = OrbBusy; a = kAmber; b = Hex(0xE07B2E, 1); title = @"Connecting"; sub = @"Traffic is blocked until the proxy is ready"; }
  else if ([p isEqual:@"blocked"]) { m = OrbBad; a = kRed; b = Hex(0x9A2F6B, 1); title = @"Traffic blocked"; sub = [NSString stringWithFormat:@"%@. Nothing can leave the phone.", Cap([_st[@"error"] length] ? _st[@"error"] : @"The proxy stopped answering")]; }
  else if (off) { title = @"Off"; sub = has ? @"Tap the cricket to wake it up" : @"Tap the cricket to add your proxies"; }
  else if ([p isEqual:@"down"]) { title = @"Service not running"; sub = @"After a restart, run your jailbreak app again. Bounce can't protect the phone until then."; }
  Slide(_state, title, 0); Slide(_sub, sub, 0);
  if (_orb.mode != m || !_n++) {
    OrbState was = _orb.mode; _orb.mode = m;
    [(RootVC *)self.parentViewController tint:a and:b];
    if (m == OrbOn && was == OrbBusy) { [_orb hop:HopUp]; [_orb burst]; Thump(); }
    if (!on) { [_spark clear]; _lt = 0; _down.text = _up.text = @"0 B/s"; _conns.text = @"0"; _time.text = @"0:00"; [self leakIdle]; }
    [UIView animateWithDuration:.5 animations:^{ self->_traffic.alpha = on ? 1 : .35; }];
  }
  _orb.enabled = ![p isEqual:@"down"];
  NSString *now = has ? _st[@"proxy"] : @"No proxies yet";
  if (_shown && on && ![_shown isEqual:now]) { [_orb hop:_dir > 0 ? HopNext : _dir < 0 ? HopPrevious : HopSpin]; if (!_busy) [self leakIdle]; } // also for switches from the volume buttons or a PC
  _shown = now;
  Slide(_proxy, now, _dir); Slide(_list, has ? [NSString stringWithFormat:@"%@, %@ proxies", _st[@"group_name"], _st[@"count"]] : @"Tap to add some", 0);
  _dir = 0;
  BOOL f = [_st[@"fav"] boolValue]; _star.image = Sym(f ? @"star.fill" : @"star", 19, UIImageSymbolWeightSemibold); _star.tintColor = f ? Hex(0xFFD24D, 1) : kFaint; _star.hidden = !has;
  if (off) {
    NSString *l = _st[@"local"] ?: @"", *r = [_real[@"for"] isEqual:l] ? _real[@"ip"] : @"", *c = _real[@"city"];
    Slide(_sees, @"Your local IP", 0);
    _ip.text = l.length ? l : @"Not connected";
    Slide(_city, !l.length ? @" " : r.length ? [NSString stringWithFormat:@"Websites see %@%@", r, c.length ? [@", " stringByAppendingString:c] : @""] : @"Apps connect directly", 0);
  } else {
    Slide(_sees, @"Websites and apps see", 0);
    if (ip.length) { _ip.text = ip; Slide(_city, [_st[@"city"] length] ? _st[@"city"] : @" ", 0); }
    else if (on) { _ip.text = !show ? @"Your proxy" : _failed ? @"No answer" : @"Checking…"; Slide(_city, !show ? @"IP lookup is off in Settings" : _failed ? @"This proxy isn't answering. Try another." : @" ", 0); }
    else { _ip.text = @"Nothing"; Slide(_city, @" ", 0); }
  }
  if (on) { int s = [_st[@"uptime"] intValue]; _time.text = s >= 3600 ? [NSString stringWithFormat:@"%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60] : [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60]; }
  if (w.length) _warn.text = w;
  if (_warnCard.hidden != !w.length) Spring(.5, 0, .8, ^{ self->_warnCard.hidden = !w.length; [self.view layoutIfNeeded]; }, nil);
  for (Press *x in _steps) x.enabled = has && (x != _steps[3] || on);
  _leak.enabled = on || _busy;
}

- (void)toggle {
  Thump();
  BOOL on = [_hold ?: _st[@"phase"] isEqual:@"off"]; // a second tap while connecting cancels
  if (on && ![_st[@"count"] intValue]) { [self pick]; return; }
  _probed = nil; _real = nil;
  _hold = on ? @"starting" : @"off";
  int op = ++_op;
  [self take:_st];
  Call(@"POST", on ? @"/enable" : @"/disable", nil, ^(id j, NSString *e) {
    if (op != self->_op) return;
    self->_hold = nil;
    if (e) Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber);
    if (!e) [self take:j];
    [self poll];
  });
}
- (void)step:(NSString *)path {
  Tick();
  _probed = nil; _failed = NO;
  if ([path isEqual:@"/fastest"]) Toast(@"hare.fill", @"Testing 10 proxies…", kMint);
  Call(@"POST", path, nil, ^(id j, NSString *e) {
    if (e) { Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber); return; }
    if ([path isEqual:@"/fastest"]) Toast(@"hare.fill", [@"Fastest: " stringByAppendingString:j[@"proxy"]], kMint);
    self->_dir = [path isEqual:@"/next"] ? 1 : [path isEqual:@"/previous"] ? -1 : 0;
    [self take:j]; [self probe];
  });
}
- (void)fav {
  BOOL on = ![_st[@"fav"] boolValue];
  Tick();
  _star.transform = CGAffineTransformMakeScale(.5, .5); Spring(.5, 0, .4, ^{ self->_star.transform = CGAffineTransformIdentity; }, nil);
  Call(@"POST", @"/fav", @{@"tag" : _st[@"proxy"] ?: @"", @"on" : on ? @"1" : @"0"}, ^(id j, NSString *e) { [self poll]; });
}
- (void)copyIP {
  if ([_ip.text componentsSeparatedByString:@"."].count != 4) return;
  Tick(); UIPasteboard.generalPasteboard.string = _ip.text; Toast(@"doc.on.doc.fill", @"Address copied", kMint);
}
- (void)pick { Tick(); RootVC *r = (id)self.parentViewController; [r go:1]; if (![_st[@"count"] intValue]) [(ProxiesVC *)r.current add]; }
- (void)activity { Tick(); [(RootVC *)self.parentViewController go:2]; }

- (void)leakIdle { if (_busy) return; _leak.label.text = @"Leak check"; _leak.icon.image = Sym(@"checkmark.shield.fill", 15, UIImageSymbolWeightSemibold); _leak.icon.tintColor = kText; }
- (void)leak {
  if (_busy) return;
  _busy = YES;
  Tick();
  Toast(@"eye.fill", @"Watching everything that leaves the phone", kMint);
  __block int left = 12;
  _leak.label.text = @"Watching 12"; _leak.icon.tintColor = kMint;
  _count = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) { if (--left < 1) [t invalidate]; else self->_leak.label.text = [NSString stringWithFormat:@"Watching %d", left]; }];
  [_leak layoutIfNeeded];
  CGRect b = _leak.bounds; b.size.width += 20;
  _leakBar.alpha = 1; _leakBar.frame = CGRectMake(0, 0, 0, b.size.height);
  [UIView animateWithDuration:12.4 delay:0 options:UIViewAnimationOptionCurveLinear | UIViewAnimationOptionAllowUserInteraction animations:^{ self->_leakBar.frame = b; } completion:nil];
  Call(@"POST", @"/leakcheck", nil, ^(id j, NSString *e) {
    self->_busy = NO; [self->_count invalidate];
    [UIView animateWithDuration:.4 animations:^{ self->_leakBar.alpha = 0; }];
    if (self->_orb.mode != OrbOn) { [self leakIdle]; return; } // turned off meanwhile
    int bad = [j[@"leaked_packets"] intValue], good = 0, lan = 0, look = 0;
    NSMutableSet *where = [NSMutableSet new];
    for (NSDictionary *f in e ? @[] : j[@"flows"]) { NSString *k = f[@"kind"]; if ([k isEqual:@"proxy"]) good += [f[@"packets"] intValue]; if ([k isEqual:@"lan"]) lan += [f[@"packets"] intValue]; if ([k isEqual:@"lookup"]) look += [f[@"packets"] intValue]; if ([k isEqual:@"LEAK"]) [where addObject:f[@"dst"]]; }
    BOOL fw = [j[@"firewall"] boolValue], ok = !e && !bad && fw;
    self->_leak.label.text = ok ? @"No leaks" : e ? @"Try again" : @"Leak found";
    self->_leak.icon.image = Sym(ok ? @"checkmark.shield.fill" : @"exclamationmark.shield.fill", 15, UIImageSymbolWeightSemibold); self->_leak.icon.tintColor = ok ? kMint : kRed;
    self->_leak.icon.transform = CGAffineTransformMakeScale(.3, .3); Spring(.6, 0, .4, ^{ self->_leak.icon.transform = CGAffineTransformIdentity; }, nil);
    if (ok) Toast(@"checkmark.shield.fill", [NSString stringWithFormat:@"%d packets, all to your proxy%@", good + look, lan ? @" or your Wi-Fi" : look ? @" or to look up its address" : @""], kMint);
    else if (e) Alert(@"Couldn't check", Cap(e));
    else Alert(bad ? @"Leak found" : @"Firewall is off", bad ? [NSString stringWithFormat:@"%d packets went directly to %@. Turn Airplane Mode on and off once, then check again.", bad, [where.allObjects componentsJoinedByString:@", "]] : @"Turn protection off and on again.");
    [[UINotificationFeedbackGenerator new] notificationOccurred:ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
  });
}
@end
