#import "Common.h"

@implementation TabVC
- (void)appear { _live = YES; }
- (void)vanish { _live = NO; }
@end

@implementation RootVC { Aurora *_sky; UIView *_stage, *_bar, *_pill; NSArray<TabVC *> *_tabs; NSMutableArray<UIControl *> *_items; NSInteger _i; }
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
- (void)viewDidLoad {
  [super viewDidLoad];
  _sky = [[Aurora alloc] initWithFrame:self.view.bounds];
  Pin(_sky, self.view, UIEdgeInsetsZero);
  _stage = [UIView new];
  Pin(_stage, self.view, UIEdgeInsetsZero);
  _tabs = @[ [HomeVC new], [ProxiesVC new], [ActivityVC new], [SettingsVC new] ];
  for (TabVC *t in _tabs) [self addChildViewController:t];

  UIVisualEffectView *b = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
  b.layer.cornerRadius = 32; b.layer.cornerCurve = kCACornerCurveContinuous; b.clipsToBounds = YES;
  b.layer.borderWidth = 1; b.layer.borderColor = Hex(0xFFFFFF, .1).CGColor;
  b.contentView.backgroundColor = Hex(0x0A1A15, .62);
  b.translatesAutoresizingMaskIntoConstraints = NO;
  [self.view addSubview:b];
  _bar = b;
  [NSLayoutConstraint activateConstraints:@[ [b.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor], [b.widthAnchor constraintEqualToConstant:304], [b.heightAnchor constraintEqualToConstant:64], [b.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:self.view.window ? -8 : -6] ]];
  CAGradientLayer *g = [CAGradientLayer layer];
  g.colors = @[ (id)Hex(0x3DF09A, .3).CGColor, (id)Hex(0x0FB8A6, .22).CGColor ]; g.startPoint = CGPointZero; g.endPoint = CGPointMake(1, 1); g.frame = CGRectMake(0, 0, 64, 48); g.cornerRadius = 24; g.cornerCurve = kCACornerCurveContinuous;
  _pill = [[UIView alloc] initWithFrame:g.frame];
  [_pill.layer addSublayer:g];
  [b.contentView addSubview:_pill];
  _items = [NSMutableArray new];
  NSArray *n = @[ @"Home", @"Proxies", @"Activity", @"Settings" ], *ic = @[ @"house.fill", @"globe", @"waveform.path.ecg", @"slider.horizontal.3" ];
  for (NSInteger i = 0; i < 4; i++) {
    UIControl *c = [[UIControl alloc] initWithFrame:CGRectMake(8 + 72 * i, 8, 72, 48)];
    UIImageView *v = [[UIImageView alloc] initWithImage:Sym(ic[i], 20, UIImageSymbolWeightSemibold)];
    v.contentMode = UIViewContentModeCenter; v.frame = c.bounds; v.tag = 1;
    [c addSubview:v];
    c.tag = i; c.isAccessibilityElement = YES; c.accessibilityLabel = n[i]; c.accessibilityTraits = UIAccessibilityTraitButton;
    [c addTarget:self action:@selector(hit:) forControlEvents:UIControlEventTouchDown];
    [b.contentView addSubview:c];
    [_items addObject:c];
  }
  _i = -1;
  [self go:0];
  NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
  [nc addObserver:self selector:@selector(sleepNow) name:UIApplicationDidEnterBackgroundNotification object:nil];
  [nc addObserver:self selector:@selector(wake) name:UIApplicationWillEnterForegroundNotification object:nil];
}
#ifdef SNAP
- (void)sleepNow {}
#else
- (void)sleepNow { if (self.current.live) [self.current vanish]; }
#endif
- (void)wake { if (!self.current.live) [self.current appear]; }
- (TabVC *)current { return _i < 0 ? nil : _tabs[_i]; }
- (void)tint:(UIColor *)a and:(UIColor *)b { [_sky tint:a and:b]; }
- (void)hit:(UIControl *)c { if (c.tag != _i) { Tick(); [self go:c.tag]; } }
- (void)go:(NSInteger)i {
  if (i == _i) return;
  TabVC *old = self.current, *new = _tabs[i];
  CGFloat dir = i > _i ? 1 : -1;
  BOOL first = _i < 0;
  _i = i;
  [self.view endEditing:YES];
  if (old) [old vanish];
  new.view.frame = _stage.bounds;
  new.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  new.view.transform = CGAffineTransformIdentity;
  [_stage addSubview:new.view];
  [new didMoveToParentViewController:self];
  [new appear];
  if (!first) {
    new.view.alpha = 0;
    new.view.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(46 * dir, 0), .97, .97);
    [UIView animateWithDuration:.18 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ old.view.alpha = 0; old.view.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(-36 * dir, 0), .97, .97); } completion:^(BOOL f) { if (self.current != old) [old.view removeFromSuperview]; old.view.alpha = 1; old.view.transform = CGAffineTransformIdentity; }];
    Spring(.5, .05, .82, ^{ new.view.alpha = 1; new.view.transform = CGAffineTransformIdentity; }, nil);
  }
  void (^mark)(void) = ^{
    self->_pill.center = self->_items[i].center;
    for (UIControl *c in self->_items) { UIImageView *v = [c viewWithTag:1]; v.tintColor = c.tag == i ? kMint : kDim; v.transform = c.tag == i ? CGAffineTransformMakeScale(1.12, 1.12) : CGAffineTransformIdentity; }
  };
  if (first) mark(); else Spring(.5, 0, .68, mark, nil);
}
@end
