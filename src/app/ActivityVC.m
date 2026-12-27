#import "Common.h"

@interface UIImage (Private)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)b format:(int)f scale:(CGFloat)s;
@end

// Icon and name of the app a connection belongs to, from the path of its bundle.
static NSArray *AppInfo(NSString *path, NSString *name) {
  static NSMutableDictionary *cache;
  if (!cache) cache = [NSMutableDictionary new];
  if (!path.length) path = @"";
  NSString *k = [path stringByAppendingString:name];
  if (cache[k]) return cache[k];
  NSDictionary *i = path.length ? [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Info.plist"]] : nil;
  NSString *n = i[@"CFBundleDisplayName"] ?: i[@"CFBundleName"] ?: name, *b = i[@"CFBundleIdentifier"];
  if ([name hasPrefix:@"Safari"]) b = @"com.apple.mobilesafari";
  UIImage *im = b && [UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)] ? [UIImage _applicationIconImageForBundleIdentifier:b format:2 scale:UIScreen.mainScreen.scale] : nil;
  return cache[k] = im ? @[ n, im ] : @[ n ];
}

@interface ConnCell : UITableViewCell
@property(nonatomic) UILabel *host, *info, *bytes, *letter;
@property(nonatomic) UIImageView *icon;
@end
@implementation ConnCell
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
  self = [super initWithStyle:s reuseIdentifier:r];
  self.backgroundColor = UIColor.clearColor; self.selectionStyle = UITableViewCellSelectionStyleNone;
  _icon = [UIImageView new]; _icon.layer.cornerRadius = 9; _icon.layer.cornerCurve = kCACornerCurveContinuous; _icon.clipsToBounds = YES;
  [_icon.widthAnchor constraintEqualToConstant:38].active = YES; [_icon.heightAnchor constraintEqualToConstant:38].active = YES;
  _letter = Text(@"", Round(17, UIFontWeightBold), kText); _letter.textAlignment = NSTextAlignmentCenter; Pin(_letter, _icon, UIEdgeInsetsZero);
  _host = Text(@"", Round(15, UIFontWeightSemibold), kText); _host.numberOfLines = 1; _host.lineBreakMode = NSLineBreakByTruncatingMiddle;
  _info = Text(@"", Round(13, UIFontWeightMedium), kDim); _info.numberOfLines = 1;
  _bytes = Text(@"", Round(12, UIFontWeightSemibold), kDim); _bytes.textAlignment = NSTextAlignmentRight; [_bytes setContentCompressionResistancePriority:1000 forAxis:0]; [_bytes setContentHuggingPriority:1000 forAxis:0];
  Pin(Stack(NO, 12, @[ _icon, Stack(YES, 1, @[ _host, _info ]), _bytes ]), self.contentView, UIEdgeInsetsMake(8, 20, 8, 20));
  return self;
}
@end

@interface ActivityVC () <UITableViewDataSource, UITableViewDelegate>
@end
@implementation ActivityVC { Segments *_seg; UITableView *_t; UITextView *_log; UILabel *_empty, *_sum; Press *_act; NSArray *_rows; NSDictionary *_logs; NSTimer *_tm; }
- (void)viewDidLoad {
  [super viewDidLoad];
  __weak ActivityVC *w = self;
  _act = [Press title:@"Close all" icon:nil tap:^{ [w action]; }]; _act.label.font = Round(15, UIFontWeightSemibold); _act.layer.cornerRadius = 19; [_act.heightAnchor constraintEqualToConstant:38].active = YES;
  _seg = [[Segments alloc] initWith:@[ @"Connections", @"History", @"Engine" ]]; [_seg addTarget:self action:@selector(change) forControlEvents:UIControlEventValueChanged];
  _sum = Text(@" ", Round(14, UIFontWeightSemibold), kDim);
  UIStackView *top = Stack(YES, 12, @[ Stack(NO, 10, @[ Text(@"Activity", Round(30, UIFontWeightHeavy), kText), [UIView new], _act ]), _seg, _sum ]);
  top.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:top];
  _t = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain]; _t.backgroundColor = UIColor.clearColor; _t.separatorStyle = UITableViewCellSeparatorStyleNone; _t.rowHeight = 56; _t.dataSource = self; _t.delegate = self; _t.contentInset = UIEdgeInsetsMake(8, 0, 100, 0); _t.indicatorStyle = UIScrollViewIndicatorStyleWhite;
  [_t registerClass:ConnCell.class forCellReuseIdentifier:@"c"];
  _log = [UITextView new]; _log.backgroundColor = UIColor.clearColor; _log.editable = NO; _log.alwaysBounceVertical = YES; _log.textContainerInset = UIEdgeInsetsMake(12, 13, 110, 13); _log.indicatorStyle = UIScrollViewIndicatorStyleWhite; _log.hidden = YES;
  _empty = Text(@"", Round(15, UIFontWeightMedium), kDim); _empty.textAlignment = NSTextAlignmentCenter; _empty.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:_empty];
  UILayoutGuide *g = self.view.safeAreaLayoutGuide;
  for (UIView *z in @[ _t, _log ]) { FadeBox *v = [[FadeBox alloc] initWith:z]; [self.view insertSubview:v atIndex:0]; [NSLayoutConstraint activateConstraints:@[ [v.topAnchor constraintEqualToAnchor:top.bottomAnchor constant:8], [v.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor], [v.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor], [v.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor] ]]; }
  [NSLayoutConstraint activateConstraints:@[ [top.topAnchor constraintEqualToAnchor:g.topAnchor constant:8], [top.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [top.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18], [_empty.topAnchor constraintEqualToAnchor:top.bottomAnchor constant:90], [_empty.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:44], [_empty.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-44] ]];
}
- (void)appear { [super appear]; [self load]; _tm = [NSTimer scheduledTimerWithTimeInterval:1.5 target:self selector:@selector(load) userInfo:nil repeats:YES]; }
- (void)vanish { [super vanish]; [_tm invalidate]; _tm = nil; }
- (void)showTab:(NSInteger)i { [self loadViewIfNeeded]; _seg.index = i; [self change]; }
- (void)change {
  BOOL c = !_seg.index;
  _act.label.text = c ? @"Close all" : @"Clear"; _logs = nil; _empty.text = @"";
  [UIView transitionWithView:self.view duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:^{ self->_t.superview.hidden = !c; self->_log.superview.hidden = c; self->_log.hidden = NO; self->_act.enabled = !c || self->_rows.count; self->_sum.hidden = !c; } completion:nil];
  [self load];
}
- (void)action {
  Tick();
  if (!_seg.index) Call(@"DELETE", @"/connections", nil, ^(id j, NSString *e) { Toast(@"xmark.circle.fill", @"Closed every connection", kMint); [self load]; });
  else Call(@"DELETE", @"/log", nil, ^(id j, NSString *e) { [self load]; });
}
- (void)load {
  if (_seg.index) {
    Call(@"GET", @"/log", nil, ^(id j, NSString *e) {
      if (e || !self->_seg.index || [j isEqual:self->_logs]) return;
      self->_logs = j;
      BOOL eng = self->_seg.index == 2;
      NSArray *l = [[j[eng ? @"engine" : @"activity"] stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsSeparatedByString:@"\n"];
      NSMutableAttributedString *s = [NSMutableAttributedString new];
      NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.paragraphSpacing = eng ? 6 : 12; ps.lineSpacing = 1;
      for (NSString *x in l.reverseObjectEnumerator) { // newest first
        if (!x.length) continue;
        NSRange sp = [x rangeOfString:@"  "];
        BOOL split = !eng && sp.location != NSNotFound;
        NSString *when = split ? [[x substringToIndex:sp.location] stringByAppendingString:@"\n"] : @"", *what = split ? [x substringFromIndex:sp.location + 2] : x;
        [s appendAttributedString:[[NSAttributedString alloc] initWithString:when attributes:@{NSFontAttributeName : Round(12, UIFontWeightSemibold), NSForegroundColorAttributeName : kFaint}]];
        [s appendAttributedString:[[NSAttributedString alloc] initWithString:[what stringByAppendingString:@"\n"] attributes:@{NSFontAttributeName : eng ? [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular] : Round(15, UIFontWeightSemibold), NSForegroundColorAttributeName : eng ? kDim : kText, NSParagraphStyleAttributeName : ps}]];
      }
      self->_log.attributedText = s;
      self->_empty.text = s.length ? @"" : eng ? @"No warnings or errors." : @"Switches and changes show up here.";
    });
    return;
  }
  if (_t.isEditing) return;
  Call(@"GET", @"/connections", nil, ^(id j, NSString *e) {
    if (self->_seg.index || self->_t.isEditing) return;
    if (e) { self->_empty.text = e; return; }
    self->_rows = j[@"list"];
    self->_sum.text = [NSString stringWithFormat:@"%lu open   ↓ %@   ↑ %@   Engine %@", (unsigned long)self->_rows.count, Bytes([j[@"down"] longLongValue]), Bytes([j[@"up"] longLongValue]), Bytes([j[@"memory"] longLongValue])];
    self->_act.enabled = self->_rows.count > 0;
    self->_empty.text = self->_rows.count ? @"" : @"Everything your apps open through the proxy shows up here while protection is on.";
    [self->_t reloadData];
  });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _rows.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
  ConnCell *c = [t dequeueReusableCellWithIdentifier:@"c" forIndexPath:p];
  NSDictionary *x = _rows[p.row];
  NSArray *a = AppInfo(x[@"path"], x[@"app"]);
  NSString *n = [a[0] length] ? a[0] : @"System";
  c.host.text = x[@"host"]; c.info.text = n;
  c.bytes.text = [NSString stringWithFormat:@"↓ %@\n↑ %@", Bytes([x[@"down"] longLongValue]), Bytes([x[@"up"] longLongValue])];
  c.icon.image = a.count > 1 ? a[1] : nil; c.letter.text = a.count > 1 ? @"" : [n substringToIndex:1].uppercaseString;
  static const uint32_t k[] = {0x2F9E77, 0x3B82C4, 0x8A63D2, 0xC4663B, 0xB2476E, 0x4F8F3A};
  unsigned sum = 0; for (NSUInteger i = 0; i < n.length; i++) sum += [n characterAtIndex:i];
  c.icon.backgroundColor = a.count > 1 ? UIColor.clearColor : Hex(k[sum % 6], .75);
  return c;
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)t trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)p {
  NSString *i = _rows[p.row][@"id"], *h = [_rows[p.row][@"host"] componentsSeparatedByString:@":"].firstObject;
  UIContextualAction *c = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Close" handler:^(id x, UIView *v, void (^fin)(BOOL)) { Call(@"DELETE", [@"/connections?id=" stringByAppendingString:i], nil, ^(id j, NSString *e) { fin(NO); [self load]; }); }];
  UIContextualAction *b = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"Block site" handler:^(id x, UIView *v, void (^fin)(BOOL)) {
    fin(NO);
    Confirm([NSString stringWithFormat:@"Block %@?", h], @"No app will be able to open it while protection is on. You can undo this in Settings, under Blocked sites.", @"Block", YES, ^{
      Call(@"GET", @"/settings", nil, ^(id j, NSString *e) { if (e) return; Call(@"POST", @"/settings", @{@"blocked" : [NSString stringWithFormat:@"%@ %@", j[@"settings"][@"blocked"], h]}, ^(id k, NSString *e2) { Toast(e2 ? @"exclamationmark.triangle.fill" : @"hand.raised.fill", e2 ? Cap(e2) : [@"Blocked " stringByAppendingString:h], e2 ? kAmber : kMint); }); });
    });
  }];
  b.backgroundColor = Hex(0xB27A1E, 1);
  return [UISwipeActionsConfiguration configurationWithActions:@[ c, b ]];
}
@end
