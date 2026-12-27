#import "Common.h"

@implementation HomeVC {
  Orb *_orb; Roll *_ip; Spark *_spark; UIStackView *_all;
  UILabel *_state, *_sub, *_city, *_proxy, *_list, *_down, *_up, *_conns, *_mem, *_time, *_warn, *_leakT, *_leakS;
  UIImageView *_star, *_shield; UIView *_warnCard, *_timePill, *_leakBar; Press *_leak;
  NSArray<Press *> *_steps;
  NSTimer *_tm; NSDictionary *_st; NSString *_probed, *_shown; BOOL _failed, _busy, _entered; long long _ld, _lu; CFTimeInterval _lt; int _n;
}
- (UIView *)stat:(NSString *)t icon:(NSString *)i color:(UIColor *)c value:(UILabel *__strong *)v {
  UIImageView *im = [[UIImageView alloc] initWithImage:Sym(i, 11, UIImageSymbolWeightBold)];
  im.tintColor = c; im.contentMode = UIViewContentModeCenter; [im setContentHuggingPriority:1000 forAxis:0];
  *v = Text(@"0 B/s", Round(17, UIFontWeightBold), kText);
  UIStackView *s = Stack(YES, 2, @[ Stack(NO, 5, @[ im, Text(t, Round(12, UIFontWeightSemibold), kDim) ]), *v ]);
  s.alignment = UIStackViewAlignmentLeading;
  return s;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  __weak HomeVC *w = self;
  // header
  UILabel *name = Text(@"Bounce", Round(30, UIFontWeightHeavy), kText);
  _time = Text(@"", Round(13, UIFontWeightSemibold), kMint);
  _timePill = [UIView new]; _timePill.backgroundColor = Hex(0x3DF09A, .13); _timePill.layer.cornerRadius = 14; _timePill.alpha = 0;
  Pin(_time, _timePill, UIEdgeInsetsMake(6, 12, 6, 12));
  UIStackView *head = Stack(NO, 10, @[ name, [UIView new], _timePill ]);
  // orb
  _orb = [Orb new];
  [_orb addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
  _state = Text(@" ", Round(25, UIFontWeightBold), kText); _sub = Text(@" ", Round(15, UIFontWeightMedium), kDim);
  _state.textAlignment = _sub.textAlignment = NSTextAlignmentCenter;
  UIStackView *mid = Stack(YES, 4, @[ _orb, _state, _sub ]);
  mid.alignment = UIStackViewAlignmentCenter;
  [mid setCustomSpacing:18 afterView:_orb];
  // warning
  _warn = Text(@"", Round(14, UIFontWeightSemibold), kAmber);
  _warnCard = [[Card alloc] initWith:_warn pad:UIEdgeInsetsMake(14, 18, 14, 18)]; _warnCard.hidden = YES;
  // address
  _ip = [Roll new]; _ip.font = Round(35, UIFontWeightBold);
  _city = Text(@" ", Round(15, UIFontWeightMedium), kDim); _city.numberOfLines = 1;
  _proxy = Text(@"None", Round(17, UIFontWeightSemibold), kText); _proxy.numberOfLines = 1;
  _list = Text(@"", Round(13, UIFontWeightMedium), kDim); _list.numberOfLines = 1;
  _star = [[UIImageView alloc] initWithImage:Sym(@"star", 19, UIImageSymbolWeightSemibold)]; _star.contentMode = UIViewContentModeCenter; _star.userInteractionEnabled = YES; _star.isAccessibilityElement = YES; _star.accessibilityLabel = @"Favorite"; _star.accessibilityTraits = UIAccessibilityTraitButton;
  [_star.widthAnchor constraintEqualToConstant:40].active = YES; [_star.heightAnchor constraintEqualToConstant:40].active = YES;
  [_star addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(fav)]];
  UIView *line = [UIView new]; line.backgroundColor = Hex(0xFFFFFF, .08); [line.heightAnchor constraintEqualToConstant:1].active = YES;
  UIStackView *who = Stack(NO, 8, @[ Stack(YES, 1, @[ _proxy, _list ]), _star ]);
  UITapGestureRecognizer *tp = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(pick)]; [who.arrangedSubviews[0] addGestureRecognizer:tp];
  UIStackView *net = Stack(YES, 2, @[ Text(@"Websites and apps see", Round(13, UIFontWeightSemibold), kDim), _ip, _city, line, who ]);
  [net setCustomSpacing:14 afterView:_city]; [net setCustomSpacing:8 afterView:line];
  Card *netC = [[Card alloc] initWith:net pad:UIEdgeInsetsMake(16, 18, 8, 12)];
  // switcher
  Press *pv = [Press title:nil icon:@"backward.fill" tap:^{ [w step:@"/previous"]; }], *rn = [Press title:@"Random" icon:@"shuffle" tap:^{ [w step:@"/random"]; }], *nx = [Press title:nil icon:@"forward.fill" tap:^{ [w step:@"/next"]; }], *fa = [Press title:nil icon:@"hare.fill" tap:^{ [w step:@"/fastest"]; }];
  pv.accessibilityLabel = @"Previous proxy"; nx.accessibilityLabel = @"Next proxy"; fa.accessibilityLabel = @"Fastest of 10";
  rn.primary = YES;
  _steps = @[ pv, rn, nx, fa ];
  UIStackView *sw = Stack(NO, 10, _steps);
  for (Press *b in _steps) { [b.heightAnchor constraintEqualToConstant:58].active = YES; if (b != rn) [b.widthAnchor constraintEqualToConstant:62].active = YES; }
  // traffic
  _spark = [Spark new]; [_spark.heightAnchor constraintEqualToConstant:70].active = YES;
  UILabel *a, *b, *c;
  UIStackView *row = Stack(NO, 8, @[ [self stat:@"Down" icon:@"arrow.down" color:kMint value:&a], [self stat:@"Up" icon:@"arrow.up" color:Hex(0x5CC8FF, 1) value:&b], [self stat:@"Open" icon:@"link" color:kAmber value:&c] ]);
  _down = a; _up = b; _conns = c; row.distribution = UIStackViewDistributionFillEqually;
  UIStackView *tr = Stack(YES, 10, @[ row, _spark ]);
  Card *trC = [[Card alloc] initWith:nil pad:UIEdgeInsetsZero]; trC.clipsToBounds = YES;
  Pin(tr, trC, UIEdgeInsetsMake(14, 0, 0, 0)); row.layoutMarginsRelativeArrangement = YES; row.layoutMargins = UIEdgeInsetsMake(0, 18, 0, 6);
  [trC addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(activity)]];
  // leak check
  _shield = [[UIImageView alloc] initWithImage:Sym(@"checkmark.shield.fill", 22, UIImageSymbolWeightSemibold)]; _shield.tintColor = kDim; [_shield.widthAnchor constraintEqualToConstant:32].active = YES; _shield.contentMode = UIViewContentModeCenter;
  _leakT = Text(@"Check for leaks", Round(17, UIFontWeightSemibold), kText); _leakS = Text(@"Watches everything leaving the phone", Round(13, UIFontWeightMedium), kDim);
  UIStackView *lt = Stack(NO, 12, @[ _shield, Stack(YES, 1, @[ _leakT, _leakS ]) ]); lt.userInteractionEnabled = NO;
  _leak = [Press title:nil icon:nil tap:^{ [w leak]; }]; _leak.layer.cornerRadius = 24; _leak.backgroundColor = kCard; _leak.layer.borderWidth = 1; _leak.layer.borderColor = Hex(0xFFFFFF, .07).CGColor; _leak.clipsToBounds = YES; _leak.accessibilityLabel = @"Check for leaks";
  _leakBar = [UIView new]; _leakBar.backgroundColor = Hex(0x3DF09A, .16); _leakBar.userInteractionEnabled = NO; [_leak insertSubview:_leakBar atIndex:0];
  Pin(lt, _leak, UIEdgeInsetsMake(15, 16, 15, 16));

  _all = Stack(YES, 14, @[ head, mid, _warnCard, netC, sw, trC, _leak ]);
  [_all setCustomSpacing:14 afterView:head]; [_all setCustomSpacing:22 afterView:mid];
  UIScrollView *sv = [UIScrollView new];
  sv.showsVerticalScrollIndicator = NO; sv.alwaysBounceVertical = YES; sv.delaysContentTouches = NO; sv.contentInset = UIEdgeInsetsMake(0, 0, 92, 0);
  FadeBox *fb = [[FadeBox alloc] initWith:sv]; fb.top = 50;
  Pin(fb, self.view, UIEdgeInsetsZero);
  _all.translatesAutoresizingMaskIntoConstraints = NO; [sv addSubview:_all];
  UILayoutGuide *g = sv.contentLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[ [_all.topAnchor constraintEqualToAnchor:g.topAnchor constant:8], [_all.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-12], [_all.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [_all.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18], [_all.widthAnchor constraintEqualToAnchor:sv.frameLayoutGuide.widthAnchor constant:-36] ]];
  [self render];
}
- (void)appear {
  [super appear];
  _probed = nil; _lt = 0;
  if (!_entered && self.view.window && !UIAccessibilityIsReduceMotionEnabled()) { // cards slide in one after the other
    _entered = YES;
    [_all.arrangedSubviews enumerateObjectsUsingBlock:^(UIView *v, NSUInteger i, BOOL *s) { v.alpha = 0; v.transform = CGAffineTransformMakeTranslation(0, 44); Spring(.75, .06 * i, .78, ^{ v.alpha = 1; v.transform = CGAffineTransformIdentity; }, nil); }];
  }
  [self poll];
  _tm = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(poll) userInfo:nil repeats:YES];
}
- (void)vanish { [super vanish]; [_tm invalidate]; _tm = nil; }

- (void)poll {
  Call(@"GET", @"/status", nil, ^(id j, NSString *e) { self->_st = e ? @{@"phase" : @"down"} : j; [self render]; [self probe]; });
  if ([_st[@"phase"] isEqual:@"protected"]) Call(@"GET", @"/connections", nil, ^(id j, NSString *e) { if (!e) [self traffic:j]; });
}
- (void)traffic:(NSDictionary *)j {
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
- (void)probe { // look up the exit address once per proxy
  if (![_st[@"phase"] isEqual:@"protected"] || [_st[@"exit_ip"] length] || ![_st[@"show_ip"] boolValue]) return;
  NSString *k = [NSString stringWithFormat:@"%@/%@", _st[@"group"], _st[@"proxy"]];
  if ([k isEqual:_probed]) return;
  _probed = k; _failed = NO;
  Call(@"POST", @"/exitip", nil, ^(id j, NSString *e) { if ([k isEqual:self->_probed]) { self->_failed = e != nil; [self poll]; } });
}
static void Fade(UILabel *l, NSString *s) {
  if ([l.text isEqual:s]) return;
  if (l.window) { CATransition *t = [CATransition animation]; t.type = kCATransitionFade; t.duration = .3; [l.layer addAnimation:t forKey:@"f"]; }
  l.text = s;
}
- (void)render {
  NSString *p = _st[@"phase"] ?: @"", *ip = _st[@"exit_ip"] ?: @"", *w = _st[@"warning"] ?: @"", *title = @" ", *sub = @" ";
  BOOL on = [p isEqual:@"protected"], has = [_st[@"count"] intValue] > 0, show = [_st[@"show_ip"] boolValue];
  OrbState m = OrbOff;
  UIColor *a = Hex(0x4A6A60, 1), *b = Hex(0x23404A, 1);
  if (on) { m = OrbOn; a = kMint; b = Hex(0x12A5C9, 1); title = @"Protected"; sub = @"All traffic goes through your proxy"; }
  else if ([p isEqual:@"starting"]) { m = OrbBusy; a = kAmber; b = Hex(0xE07B2E, 1); title = @"Connecting"; sub = @"Traffic is blocked until the proxy is ready"; }
  else if ([p isEqual:@"blocked"]) { m = OrbBad; a = kRed; b = Hex(0x9A2F6B, 1); title = @"Traffic blocked"; sub = [NSString stringWithFormat:@"%@. Nothing can leave the phone.", Cap(_st[@"error"] ?: @"")]; }
  else if ([p isEqual:@"off"]) { title = @"Off"; sub = has ? @"Tap the cricket to turn protection on" : @"Add a proxy list to get started"; }
  else if ([p isEqual:@"down"]) { title = @"Service not running"; sub = @"After a restart, run your jailbreak app again. Bounce can't protect the phone until then."; }
  Fade(_state, title); Fade(_sub, sub);
  if (_orb.mode != m || !_n++) { OrbState was = _orb.mode; _orb.mode = m; [(RootVC *)self.parentViewController tint:a and:b]; if (m == OrbOn && was == OrbBusy) { [_orb hop]; Thump(); } if (!on) { [_spark clear]; _lt = 0; _down.text = _up.text = @"0 B/s"; _conns.text = @"0"; } }
  _orb.enabled = ![p isEqual:@"down"];
  NSString *now = has ? _st[@"proxy"] : @"None";
  if (_shown && on && ![_shown isEqual:now]) [_orb hop]; // also for switches from the volume buttons or a PC
  _shown = now;
  Fade(_proxy, now); Fade(_list, has ? [NSString stringWithFormat:@"%@, %@ proxies", _st[@"group_name"], _st[@"count"]] : @"Tap to add proxies");
  BOOL f = [_st[@"fav"] boolValue]; _star.image = Sym(f ? @"star.fill" : @"star", 19, UIImageSymbolWeightSemibold); _star.tintColor = f ? Hex(0xFFD24D, 1) : kFaint; _star.hidden = !has;
  if (ip.length) { _ip.text = ip; Fade(_city, [_st[@"city"] length] ? _st[@"city"] : @" "); }
  else if (on) { _ip.text = !show ? @"Your proxy" : _failed ? @"No answer" : @"Checking…"; Fade(_city, !show ? @"Exit IP lookup is off in Settings" : _failed ? @"This proxy isn't answering. Try another." : @" "); }
  else { _ip.text = [p isEqual:@"off"] ? @"Your real IP" : @"Nothing"; Fade(_city, [p isEqual:@"off"] ? @"Apps connect directly" : @" "); }
  int s = [_st[@"uptime"] intValue];
  _time.text = s >= 3600 ? [NSString stringWithFormat:@"%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60] : [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
  if ((_timePill.alpha > .5) != on) [UIView animateWithDuration:.3 animations:^{ self->_timePill.alpha = on; }];
  _warn.text = w;
  if (_warnCard.hidden != !w.length) Spring(.5, 0, .8, ^{ self->_warnCard.hidden = !w.length; [self.view layoutIfNeeded]; }, nil);
  for (Press *x in _steps) x.enabled = has && (x != _steps[3] || on);
  _leak.enabled = on || _busy;
}

- (void)toggle {
  Thump();
  if (![_st[@"phase"] isEqual:@"off"]) { Confirm(@"Turn protection off?", @"Apps will go back to using your real IP address.", @"Turn off", YES, ^{ Call(@"POST", @"/disable", nil, ^(id j, NSString *e) { [self poll]; }); }); return; }
  if (![_st[@"count"] intValue]) { [self pick]; return; }
  _probed = nil;
  NSMutableDictionary *m = [_st mutableCopy]; m[@"phase"] = @"starting"; _st = m;
  [self render];
  Call(@"POST", @"/enable", nil, ^(id j, NSString *e) { if (e) Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber); [self poll]; });
}
- (void)step:(NSString *)path {
  Tick();
  _probed = nil; _failed = NO;
  if ([path isEqual:@"/fastest"]) Toast(@"hare.fill", @"Testing 10 proxies…", kMint);
  Call(@"POST", path, nil, ^(id j, NSString *e) {
    if (e) { Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber); return; }
    if ([path isEqual:@"/fastest"]) Toast(@"hare.fill", [@"Fastest: " stringByAppendingString:j[@"proxy"]], kMint);
    self->_st = j; [self render]; [self probe];
  });
}
- (void)fav {
  BOOL on = ![_st[@"fav"] boolValue];
  Tick();
  _star.transform = CGAffineTransformMakeScale(.5, .5); Spring(.5, 0, .4, ^{ self->_star.transform = CGAffineTransformIdentity; }, nil);
  Call(@"POST", @"/fav", @{@"tag" : _st[@"proxy"] ?: @"", @"on" : on ? @"1" : @"0"}, ^(id j, NSString *e) { [self poll]; });
}
- (void)pick { Tick(); [(RootVC *)self.parentViewController go:1]; }
- (void)activity { Tick(); [(RootVC *)self.parentViewController go:2]; }

- (void)leak {
  if (_busy) return;
  _busy = YES;
  Tick();
  Fade(_leakT, @"Watching all traffic…"); Fade(_leakS, @"12 seconds"); _shield.tintColor = kMint;
  CGRect b = _leak.bounds;
  _leakBar.alpha = 1; _leakBar.frame = CGRectMake(0, 0, 0, b.size.height);
  [UIView animateWithDuration:12.4 delay:0 options:UIViewAnimationOptionCurveLinear | UIViewAnimationOptionAllowUserInteraction animations:^{ self->_leakBar.frame = b; } completion:nil];
  Call(@"POST", @"/leakcheck", nil, ^(id j, NSString *e) {
    self->_busy = NO;
    [UIView animateWithDuration:.4 animations:^{ self->_leakBar.alpha = 0; }];
    int bad = [j[@"leaked_packets"] intValue], good = 0, lan = 0;
    NSMutableSet *where = [NSMutableSet new];
    for (NSDictionary *f in e ? @[] : j[@"flows"]) { NSString *k = f[@"kind"]; if ([k isEqual:@"proxy"]) good += [f[@"packets"] intValue]; if ([k isEqual:@"lan"]) lan += [f[@"packets"] intValue]; if ([k isEqual:@"LEAK"]) [where addObject:f[@"dst"]]; }
    BOOL ok = !e && !bad && [j[@"firewall"] boolValue];
    Fade(self->_leakT, e ? @"Couldn't check" : bad ? @"Leak found" : ok ? @"No leaks" : @"Firewall is off");
    Fade(self->_leakS, e ? Cap(e) : bad ? [NSString stringWithFormat:@"%d packets went directly to %@. Turn Airplane Mode on and off once.", bad, [where.allObjects componentsJoinedByString:@", "]] : ok ? [NSString stringWithFormat:@"%d packets, all to your proxy%@", good, lan ? @" or your Wi-Fi" : @""] : @"Turn protection off and on again");
    self->_shield.image = Sym(ok ? @"checkmark.shield.fill" : @"exclamationmark.shield.fill", 22, UIImageSymbolWeightSemibold); self->_shield.tintColor = ok ? kMint : kRed;
    self->_shield.transform = CGAffineTransformMakeScale(.4, .4); Spring(.6, 0, .45, ^{ self->_shield.transform = CGAffineTransformIdentity; }, nil);
    [[UINotificationFeedbackGenerator new] notificationOccurred:ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
  });
}
@end
