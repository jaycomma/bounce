#import "Theme.h"

UIColor *Hex(uint32_t c, CGFloat a) { return [UIColor colorWithRed:(c >> 16 & 255) / 255. green:(c >> 8 & 255) / 255. blue:(c & 255) / 255. alpha:a]; }
UIFont *Round(CGFloat s, UIFontWeight w) {
  UIFontDescriptor *d = [[UIFont monospacedDigitSystemFontOfSize:s weight:w].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
  return d ? [UIFont fontWithDescriptor:d size:s] : [UIFont systemFontOfSize:s weight:w];
}
UILabel *Text(NSString *s, UIFont *f, UIColor *c) { UILabel *l = [UILabel new]; l.text = s; l.font = f; l.textColor = c; l.numberOfLines = 0; return l; }
UIImage *Sym(NSString *n, CGFloat s, UIImageSymbolWeight w) { return [UIImage systemImageNamed:n withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:s weight:w]]; }
UIStackView *Stack(BOOL v, CGFloat sp, NSArray *views) {
  UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:views];
  s.axis = v ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
  s.spacing = sp;
  if (!v) { s.alignment = UIStackViewAlignmentCenter; for (UIView *x in views) if ([x isKindOfClass:UILabel.class]) ((UILabel *)x).numberOfLines = 1; }
  return s;
}
void Pin(UIView *v, UIView *to, UIEdgeInsets i) {
  v.translatesAutoresizingMaskIntoConstraints = NO;
  if (v.superview != to) [to addSubview:v];
  [NSLayoutConstraint activateConstraints:@[ [v.topAnchor constraintEqualToAnchor:to.topAnchor constant:i.top], [v.bottomAnchor constraintEqualToAnchor:to.bottomAnchor constant:-i.bottom], [v.leadingAnchor constraintEqualToAnchor:to.leadingAnchor constant:i.left], [v.trailingAnchor constraintEqualToAnchor:to.trailingAnchor constant:-i.right] ]];
}
void Spring(NSTimeInterval d, NSTimeInterval delay, CGFloat damp, void (^a)(void), void (^done)(void)) {
  [UIView animateWithDuration:d delay:delay usingSpringWithDamping:damp initialSpringVelocity:.4 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:a completion:^(BOOL f) { if (done) done(); }];
}
static BOOL Calm(void) { return UIAccessibilityIsReduceMotionEnabled(); }
static CABasicAnimation *Loop(NSString *k, id from, id to, NSTimeInterval d) {
  CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:k];
  a.fromValue = from; a.toValue = to; a.duration = d; a.repeatCount = HUGE_VALF; a.removedOnCompletion = NO; // survives going to the background
  return a;
}

void Toast(NSString *icon, NSString *text, UIColor *c) {
  static __weak UIView *old;
  UIWindow *w = UIApplication.sharedApplication.windows.firstObject;
  UIView *o = old;
  [UIView animateWithDuration:.2 animations:^{ o.alpha = 0; } completion:^(BOOL f) { [o removeFromSuperview]; }];
  UIImageView *i = [[UIImageView alloc] initWithImage:Sym(icon, 16, UIImageSymbolWeightSemibold)];
  i.tintColor = c;
  [i setContentHuggingPriority:1000 forAxis:0];
  [i setContentCompressionResistancePriority:1000 forAxis:0];
  UIVisualEffectView *b = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
  b.layer.cornerRadius = 22; b.layer.cornerCurve = kCACornerCurveContinuous; b.clipsToBounds = YES;
  b.layer.borderWidth = 1; b.layer.borderColor = Hex(0xFFFFFF, .1).CGColor;
  UIStackView *s = Stack(NO, 10, @[ i, Text(text, Round(15, UIFontWeightSemibold), kText) ]);
  Pin(s, b.contentView, UIEdgeInsetsMake(12, 16, 12, 18));
  b.translatesAutoresizingMaskIntoConstraints = NO;
  b.userInteractionEnabled = NO;
  [w addSubview:b];
  [NSLayoutConstraint activateConstraints:@[ [b.centerXAnchor constraintEqualToAnchor:w.centerXAnchor], [b.topAnchor constraintEqualToAnchor:w.safeAreaLayoutGuide.topAnchor constant:4], [b.widthAnchor constraintLessThanOrEqualToAnchor:w.widthAnchor constant:-40], [b.heightAnchor constraintGreaterThanOrEqualToConstant:44] ]];
  [w layoutIfNeeded];
  b.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(0, -110), .8, .8);
  old = b;
  Spring(.55, 0, .72, ^{ b.transform = CGAffineTransformIdentity; }, nil);
  UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2.6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
    [UIView animateWithDuration:.3 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ b.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(0, -90), .85, .85); b.alpha = 0; } completion:^(BOOL f) { [b removeFromSuperview]; }];
  });
}

@implementation Card
- (instancetype)initWith:(UIView *)content pad:(UIEdgeInsets)p {
  self = [super initWithFrame:CGRectZero];
  self.backgroundColor = kCard;
  self.layer.cornerRadius = 24;
  self.layer.cornerCurve = kCACornerCurveContinuous;
  self.layer.borderWidth = 1;
  self.layer.borderColor = Hex(0xFFFFFF, .07).CGColor;
  if (content) Pin(content, self, p);
  return self;
}
@end

@implementation Press { CAGradientLayer *_g; UIStackView *_s; }
+ (instancetype)title:(NSString *)t icon:(NSString *)i tap:(void (^)(void))tap {
  Press *p = [Press new];
  p.tap = tap;
  p->_label = Text(t, Round(17, UIFontWeightSemibold), kText);
  p->_label.numberOfLines = 1;
  p->_label.hidden = !t;
  p->_icon = [[UIImageView alloc] initWithImage:i ? Sym(i, 18, UIImageSymbolWeightSemibold) : nil];
  p->_icon.tintColor = kText;
  p->_icon.contentMode = UIViewContentModeCenter;
  p->_icon.hidden = !i;
  p->_s = Stack(NO, 9, @[ p->_icon, p->_label ]);
  p->_s.userInteractionEnabled = NO;
  p->_s.translatesAutoresizingMaskIntoConstraints = NO;
  [p addSubview:p->_s];
  [NSLayoutConstraint activateConstraints:@[ [p->_s.centerXAnchor constraintEqualToAnchor:p.centerXAnchor], [p->_s.centerYAnchor constraintEqualToAnchor:p.centerYAnchor], [p.widthAnchor constraintGreaterThanOrEqualToAnchor:p->_s.widthAnchor constant:28] ]];
  NSLayoutConstraint *hug = [p.widthAnchor constraintEqualToAnchor:p->_s.widthAnchor constant:32]; hug.priority = 200; hug.active = YES;
  p.backgroundColor = Hex(0xFFFFFF, .09);
  p.layer.cornerRadius = 20;
  p.layer.cornerCurve = kCACornerCurveContinuous;
  p.isAccessibilityElement = YES;
  p.accessibilityTraits = UIAccessibilityTraitButton;
  p.accessibilityLabel = t;
  [p addTarget:p action:@selector(fire) forControlEvents:UIControlEventTouchUpInside];
  return p;
}
- (void)fire { if (_tap) _tap(); }
- (void)setPrimary:(BOOL)v {
  _primary = v;
  if (v && !_g) { _g = [CAGradientLayer layer]; _g.startPoint = CGPointMake(0, 0); _g.endPoint = CGPointMake(1, 1); _g.colors = @[ (id)kMint.CGColor, (id)kTeal.CGColor ]; _g.cornerCurve = kCACornerCurveContinuous; [self.layer insertSublayer:_g atIndex:0]; [self setNeedsLayout]; }
  _g.hidden = !v;
  _label.textColor = _icon.tintColor = v ? kInk : kText;
}
- (void)layoutSubviews { [super layoutSubviews]; [CATransaction begin]; [CATransaction setDisableActions:YES]; _g.frame = self.bounds; _g.cornerRadius = self.layer.cornerRadius; [CATransaction commit]; }
- (void)setHighlighted:(BOOL)h {
  if (h == self.highlighted) return;
  [super setHighlighted:h];
  Spring(h ? .22 : .5, 0, h ? 1 : .45, ^{ self.transform = h ? CGAffineTransformMakeScale(.93, .93) : CGAffineTransformIdentity; self.alpha = h ? .85 : self.enabled ? 1 : .4; }, nil);
}
- (void)setEnabled:(BOOL)e { [super setEnabled:e]; self.alpha = e ? 1 : .4; }
@end

@implementation FadeBox { CAGradientLayer *_m; }
- (instancetype)initWith:(UIView *)v {
  self = [super initWithFrame:CGRectZero];
  _m = [CAGradientLayer layer]; _m.colors = @[ (id)UIColor.clearColor.CGColor, (id)UIColor.blackColor.CGColor, (id)UIColor.blackColor.CGColor, (id)Hex(0, .12).CGColor ]; _top = 16; self.layer.mask = _m;
  Pin(v, self, UIEdgeInsetsZero);
  self.translatesAutoresizingMaskIntoConstraints = NO;
  return self;
}
- (void)layoutSubviews { [super layoutSubviews]; [CATransaction begin]; [CATransaction setDisableActions:YES]; _m.frame = self.bounds; CGFloat h = MAX(200, self.bounds.size.height); _m.locations = @[ @0, @(_top / h), @(1 - 130 / h), @(1 - 62 / h) ]; [CATransaction commit]; }
@end

@implementation Segments { UIView *_pill; NSArray<UILabel *> *_l; }
- (instancetype)initWith:(NSArray<NSString *> *)t {
  self = [super initWithFrame:CGRectZero];
  self.backgroundColor = Hex(0xFFFFFF, .07);
  self.layer.cornerRadius = 19;
  _pill = [UIView new];
  _pill.backgroundColor = Hex(0xFFFFFF, .16);
  _pill.layer.cornerRadius = 16;
  _pill.userInteractionEnabled = NO;
  [self addSubview:_pill];
  NSMutableArray *a = [NSMutableArray new];
  for (NSString *s in t) { UILabel *l = Text(s, Round(14, UIFontWeightSemibold), kDim); l.textAlignment = NSTextAlignmentCenter; l.isAccessibilityElement = YES; l.accessibilityTraits = UIAccessibilityTraitButton; [self addSubview:l]; [a addObject:l]; }
  _l = a;
  [self.heightAnchor constraintEqualToConstant:38].active = YES;
  [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap:)]];
  return self;
}
- (void)place { CGFloat w = (self.bounds.size.width - 6) / _l.count; _pill.frame = CGRectMake(3 + w * _index, 3, w, self.bounds.size.height - 6); [_l enumerateObjectsUsingBlock:^(UILabel *l, NSUInteger i, BOOL *s) { l.frame = CGRectMake(3 + w * i, 0, w, self.bounds.size.height); l.textColor = i == self->_index ? kText : kDim; }]; }
- (void)layoutSubviews { [super layoutSubviews]; [self place]; }
- (void)setIndex:(NSInteger)i { _index = i; if (self.window) Spring(.45, 0, .75, ^{ [self place]; }, nil); else [self place]; }
- (void)tap:(UITapGestureRecognizer *)g {
  NSInteger i = MIN((NSInteger)_l.count - 1, MAX(0, (NSInteger)([g locationInView:self].x / (self.bounds.size.width / _l.count))));
  if (i == _index) return;
  self.index = i;
  UISelectionFeedbackGenerator *f = [UISelectionFeedbackGenerator new];
  [f selectionChanged];
  [self sendActionsForControlEvents:UIControlEventValueChanged];
}
@end

@implementation Roll { UIView *_box; NSMutableArray<UILabel *> *_l; }
- (instancetype)initWithFrame:(CGRect)f { self = [super initWithFrame:f]; _box = [UIView new]; _l = [NSMutableArray new]; _font = Round(36, UIFontWeightBold); [self addSubview:_box]; self.clipsToBounds = YES; self.isAccessibilityElement = YES; return self; }
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, ceil(_font.lineHeight)); }
- (void)setText:(NSString *)t {
  t = t ?: @"";
  if ([t isEqual:_text]) return;
  BOOL move = _text.length && self.window && !Calm();
  _text = [t copy];
  self.accessibilityLabel = t;
  NSMutableArray *n = [NSMutableArray new];
  CGFloat x = 0, h = ceil(_font.lineHeight);
  for (NSUInteger i = 0; i < t.length; i++) {
    NSString *c = [t substringWithRange:NSMakeRange(i, 1)];
    UILabel *o = i < _l.count ? _l[i] : nil, *l = o;
    CGFloat w = ceil([c sizeWithAttributes:@{NSFontAttributeName : _font}].width * 2) / 2;
    if (![o.text isEqual:c]) {
      l = Text(c, _font, kText);
      l.frame = CGRectMake(x, 0, w, h);
      [_box addSubview:l];
      if (move) {
        l.transform = CGAffineTransformMakeTranslation(0, h * .9); l.alpha = 0;
        Spring(.55, i * .022, .68, ^{ l.transform = CGAffineTransformIdentity; l.alpha = 1; }, nil);
        [UIView animateWithDuration:.22 delay:i * .022 options:UIViewAnimationOptionCurveEaseIn animations:^{ o.transform = CGAffineTransformMakeTranslation(0, -h * .8); o.alpha = 0; } completion:^(BOOL f) { [o removeFromSuperview]; }];
      } else [o removeFromSuperview];
    } else [UIView animateWithDuration:move ? .3 : 0 animations:^{ l.bounds = CGRectMake(0, 0, w, h); l.center = CGPointMake(x + w / 2, h / 2); }];
    [n addObject:l];
    x += w;
  }
  for (NSUInteger i = t.length; i < _l.count; i++) { UILabel *o = _l[i]; [UIView animateWithDuration:move ? .22 : 0 animations:^{ o.alpha = 0; } completion:^(BOOL f) { [o removeFromSuperview]; }]; }
  _l = n;
  _box.bounds = CGRectMake(0, 0, x, h);
  [self setNeedsLayout];
}
- (void)layoutSubviews { [super layoutSubviews]; CGSize b = _box.bounds.size; if (!b.width) return; CGFloat k = MIN(1, self.bounds.size.width / b.width); _box.transform = CGAffineTransformMakeScale(k, k); _box.center = CGPointMake(b.width * k / 2, self.bounds.size.height / 2); }
@end

@implementation Spark { CAShapeLayer *_line, *_up, *_mask; CAGradientLayer *_fill; NSMutableArray *_d, *_u; double _top; }
- (instancetype)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  _d = [NSMutableArray new]; _u = [NSMutableArray new]; _top = 20000;
  _fill = [CAGradientLayer layer]; _fill.colors = @[ (id)Hex(0x3DF09A, .38).CGColor, (id)Hex(0x3DF09A, 0).CGColor ]; _mask = [CAShapeLayer layer]; _fill.mask = _mask;
  _line = [CAShapeLayer layer]; _line.strokeColor = kMint.CGColor; _up = [CAShapeLayer layer]; _up.strokeColor = Hex(0x5CC8FF, .9).CGColor;
  for (CAShapeLayer *l in @[ _line, _up ]) { l.fillColor = nil; l.lineWidth = 2; l.lineCap = kCALineCapRound; l.lineJoin = kCALineJoinRound; }
  [self.layer addSublayer:_fill]; [self.layer addSublayer:_up]; [self.layer addSublayer:_line];
  self.clipsToBounds = YES;
  [self clear];
  return self;
}
- (void)clear { [_d removeAllObjects]; [_u removeAllObjects]; for (int i = 0; i < 42; i++) { [_d addObject:@0]; [_u addObject:@0]; } _top = 20000; [self draw:NO]; }
- (void)push:(double)d up:(double)u {
  [_d addObject:@(d)]; [_u addObject:@(u)]; [_d removeObjectAtIndex:0]; [_u removeObjectAtIndex:0];
  double m = 20000;
  for (NSArray *a in @[ _d, _u ]) for (NSNumber *n in a) m = MAX(m, n.doubleValue);
  _top = m > _top ? m : _top + (m - _top) * .25;
  [self draw:YES];
}
- (UIBezierPath *)path:(NSArray *)v shift:(CGFloat)s {
  CGSize z = self.bounds.size; CGFloat w = z.width / (v.count - 2), h = z.height - 6;
  UIBezierPath *p = [UIBezierPath bezierPath]; CGPoint o = CGPointZero;
  for (NSUInteger i = 0; i < v.count; i++) {
    CGPoint q = CGPointMake((i + s) * w - w, 3 + h * (1 - sqrt([v[i] doubleValue] / _top)));
    if (!i) [p moveToPoint:q]; else [p addCurveToPoint:q controlPoint1:CGPointMake((o.x + q.x) / 2, o.y) controlPoint2:CGPointMake((o.x + q.x) / 2, q.y)];
    o = q;
  }
  return p;
}
- (void)draw:(BOOL)slide {
  if (!self.bounds.size.width) return;
  [CATransaction begin]; [CATransaction setDisableActions:YES];
  _fill.frame = self.bounds;
  void (^set)(CAShapeLayer *, NSArray *, BOOL) = ^(CAShapeLayer *l, NSArray *v, BOOL close) {
    UIBezierPath *a = [self path:v shift:1], *b = [self path:v shift:0];
    if (close) for (UIBezierPath *p in @[ a, b ]) { [p addLineToPoint:CGPointMake(p.currentPoint.x, 400)]; [p addLineToPoint:CGPointMake(-60, 400)]; [p closePath]; }
    l.path = b.CGPath;
    if (slide) { CABasicAnimation *x = [CABasicAnimation animationWithKeyPath:@"path"]; x.fromValue = (id)a.CGPath; x.toValue = (id)b.CGPath; x.duration = 1; [l addAnimation:x forKey:@"p"]; }
  };
  set(_line, _d, NO); set(_up, _u, NO); set(_mask, _d, YES);
  [CATransaction commit];
}
- (void)layoutSubviews { [super layoutSubviews]; [self draw:NO]; }
@end

@implementation Orb { CAGradientLayer *_core, *_ring, *_shine; CAShapeLayer *_arc; NSMutableArray<CALayer *> *_rip; UIImageView *_bug; CALayer *_glow; }
- (instancetype)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  _rip = [NSMutableArray new];
  for (int i = 0; i < 3; i++) { CALayer *r = [CALayer layer]; r.borderWidth = 1.5; r.opacity = 0; [self.layer addSublayer:r]; [_rip addObject:r]; }
  _glow = [CALayer layer]; _glow.shadowRadius = 34; _glow.shadowOffset = CGSizeZero; [self.layer addSublayer:_glow];
  _ring = [CAGradientLayer layer]; _ring.type = kCAGradientLayerConic; _ring.startPoint = CGPointMake(.5, .5); _ring.endPoint = CGPointMake(.5, 0);
  _arc = [CAShapeLayer layer]; _arc.fillColor = nil; _arc.strokeColor = UIColor.whiteColor.CGColor; _arc.lineWidth = 5; _ring.mask = _arc; [self.layer addSublayer:_ring];
  _core = [CAGradientLayer layer]; _core.startPoint = CGPointMake(.2, 0); _core.endPoint = CGPointMake(.8, 1); [self.layer addSublayer:_core];
  _shine = [CAGradientLayer layer]; _shine.colors = @[ (id)Hex(0xFFFFFF, .28).CGColor, (id)Hex(0xFFFFFF, 0).CGColor ]; _shine.endPoint = CGPointMake(.5, .55); [self.layer addSublayer:_shine];
  _bug = [[UIImageView alloc] initWithImage:[[UIImage imageNamed:@"cricket"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
  [self addSubview:_bug];
  self.isAccessibilityElement = YES; self.accessibilityTraits = UIAccessibilityTraitButton; self.accessibilityLabel = @"Protection";
  self.mode = OrbOff;
  return self;
}
- (CGSize)intrinsicContentSize { return CGSizeMake(196, 196); }
- (void)layoutSubviews {
  [super layoutSubviews];
  [CATransaction begin]; [CATransaction setDisableActions:YES];
  CGRect b = self.bounds, in = CGRectInset(b, 15, 15);
  for (CALayer *r in _rip) { r.bounds = b; r.position = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)); r.cornerRadius = b.size.width / 2; }
  _ring.bounds = b; _ring.position = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b)); _arc.frame = b; _arc.path = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(b, 4, 4)].CGPath;
  _core.frame = in; _core.cornerRadius = in.size.width / 2;
  _shine.frame = CGRectInset(in, 2, 2); _shine.cornerRadius = _shine.frame.size.width / 2;
  _glow.frame = in; _glow.shadowPath = [UIBezierPath bezierPathWithOvalInRect:_glow.bounds].CGPath;
  _bug.bounds = CGRectMake(0, 0, 112, 112); _bug.center = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
  [CATransaction commit];
}
- (void)setMode:(OrbState)m {
  _mode = m;
  UIColor *a = Hex(0x34433E, 1), *b = Hex(0x18221F, 1), *g = UIColor.clearColor, *ink = Hex(0xFFFFFF, .75);
  if (m == OrbOn) { a = Hex(0x4CF7A5, 1); b = Hex(0x0A9C8E, 1); g = kMint; ink = Hex(0x053A2C, 1); }
  if (m == OrbBusy) { a = Hex(0xFFD27A, 1); b = Hex(0xE07B2E, 1); g = kAmber; ink = Hex(0x4A2503, 1); }
  if (m == OrbBad) { a = Hex(0xFF8A7A, 1); b = Hex(0xC22F48, 1); g = kRed; ink = Hex(0x43060F, 1); }
  [CATransaction begin]; [CATransaction setAnimationDuration:.6];
  _core.colors = @[ (id)a.CGColor, (id)b.CGColor ];
  UIColor *r = m == OrbOff ? Hex(0xFFFFFF, .25) : a;
  _ring.colors = @[ (id)[r colorWithAlphaComponent:0].CGColor, (id)[r colorWithAlphaComponent:.15].CGColor, (id)r.CGColor ];
  _glow.shadowColor = g.CGColor; _glow.shadowOpacity = m == OrbOff ? 0 : .55;
  for (CALayer *l in _rip) l.borderColor = a.CGColor;
  [CATransaction commit];
  [UIView transitionWithView:_bug duration:.4 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ self->_bug.tintColor = ink; } completion:nil];
  [_ring removeAnimationForKey:@"spin"];
  if (m != OrbOff && !Calm()) [_ring addAnimation:Loop(@"transform.rotation.z", @0, @(2 * M_PI), m == OrbBusy ? .9 : 7) forKey:@"spin"];
  for (NSUInteger i = 0; i < 3; i++) {
    [_rip[i] removeAnimationForKey:@"r"];
    if (m != OrbOn || Calm()) continue;
    CAAnimationGroup *q = [CAAnimationGroup animation];
    CABasicAnimation *s = [CABasicAnimation animationWithKeyPath:@"transform.scale"], *o = [CABasicAnimation animationWithKeyPath:@"opacity"];
    s.fromValue = @.96; s.toValue = @1.55; o.fromValue = @.5; o.toValue = @0;
    q.animations = @[ s, o ]; q.duration = 3.6; q.beginTime = CACurrentMediaTime() + i * 1.2; q.repeatCount = HUGE_VALF; q.removedOnCompletion = NO; q.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [_rip[i] addAnimation:q forKey:@"r"];
  }
  self.accessibilityValue = @[ @"Off", @"Connecting", @"On", @"Traffic blocked" ][m];
}
- (void)setHighlighted:(BOOL)h { if (h == self.highlighted) return; [super setHighlighted:h]; Spring(h ? .25 : .7, 0, h ? 1 : .4, ^{ self.transform = h ? CGAffineTransformMakeScale(.92, .92) : CGAffineTransformIdentity; }, nil); }
- (void)hop { // crouch, jump, land
  if (Calm() || !self.window) return;
  NSArray *t = @[ @0, @.16, @.46, @.74, @.84, @1 ];
  CAKeyframeAnimation *y = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"], *sy = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale.y"], *sx = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale.x"], *r = [CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
  y.values = @[ @0, @7, @-52, @4, @2, @0 ]; sy.values = @[ @1, @.8, @1.1, @.84, @1.04, @1 ]; sx.values = @[ @1, @1.1, @.95, @1.1, @.98, @1 ]; r.values = @[ @0, @.05, @-.24, @.06, @0, @0 ];
  CAMediaTimingFunction *out = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut], *in = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn], *io = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
  for (CAKeyframeAnimation *k in @[ y, sy, sx, r ]) { k.keyTimes = t; k.timingFunctions = @[ out, out, in, out, io ]; }
  CAAnimationGroup *g = [CAAnimationGroup animation]; g.animations = @[ y, sy, sx, r ]; g.duration = .72;
  [_bug.layer addAnimation:g forKey:@"hop"];
}
@end

@implementation Aurora { CAGradientLayer *_a, *_b; }
- (instancetype)initWithFrame:(CGRect)f {
  self = [super initWithFrame:f];
  self.backgroundColor = kInk;
  self.userInteractionEnabled = NO;
  _a = [CAGradientLayer layer]; _b = [CAGradientLayer layer];
  for (CAGradientLayer *g in @[ _a, _b ]) { g.type = kCAGradientLayerRadial; g.startPoint = CGPointMake(.5, .5); g.endPoint = CGPointMake(1, 1); [self.layer addSublayer:g]; }
  [self tint:Hex(0x4A6A60, 1) and:Hex(0x23404A, 1)];
  return self;
}
- (void)layoutSubviews {
  [super layoutSubviews];
  CGSize z = self.bounds.size;
  [CATransaction begin]; [CATransaction setDisableActions:YES];
  _a.frame = CGRectMake(-z.width * .45, -z.width * .55, z.width * 1.7, z.width * 1.7);
  _b.frame = CGRectMake(z.width * .1, z.height * .5, z.width * 1.5, z.width * 1.5);
  [CATransaction commit];
  if (Calm() || [_a animationForKey:@"x"]) return;
  void (^drift)(CALayer *, NSString *, CGFloat, CGFloat, NSTimeInterval) = ^(CALayer *l, NSString *k, CGFloat a, CGFloat b, NSTimeInterval d) { CABasicAnimation *x = Loop(k, @(a), @(b), d); x.autoreverses = YES; x.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]; [l addAnimation:x forKey:[k substringFromIndex:k.length - 1]]; };
  drift(_a, @"transform.translation.x", -40, 70, 11); drift(_a, @"transform.translation.y", -20, 60, 8);
  drift(_b, @"transform.translation.x", 50, -90, 13); drift(_b, @"transform.translation.y", 30, -70, 10);
}
- (void)tint:(UIColor *)a and:(UIColor *)b {
  [CATransaction begin]; [CATransaction setAnimationDuration:1.2];
  _a.colors = @[ (id)[a colorWithAlphaComponent:.34].CGColor, (id)[a colorWithAlphaComponent:.1].CGColor, (id)[a colorWithAlphaComponent:0].CGColor ];
  _b.colors = @[ (id)[b colorWithAlphaComponent:.26].CGColor, (id)[b colorWithAlphaComponent:.08].CGColor, (id)[b colorWithAlphaComponent:0].CGColor ];
  [CATransaction commit];
}
@end
