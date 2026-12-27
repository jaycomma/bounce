#import "Common.h"

@interface ProxyCell : UITableViewCell
@property(nonatomic) UILabel *name, *ms;
@property(nonatomic) UIImageView *mark, *star;
@property(nonatomic) UIView *box, *pill;
@property(nonatomic, copy) void (^onStar)(void);
@end
@implementation ProxyCell
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
  self = [super initWithStyle:s reuseIdentifier:r];
  self.backgroundColor = UIColor.clearColor; self.selectionStyle = UITableViewCellSelectionStyleNone;
  _box = [UIView new]; _box.layer.cornerRadius = 18; _box.layer.cornerCurve = kCACornerCurveContinuous; _box.layer.borderWidth = 1;
  Pin(_box, self.contentView, UIEdgeInsetsMake(4, 18, 4, 18));
  _mark = [[UIImageView alloc] initWithImage:[[UIImage imageNamed:@"cricket"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]]; _mark.tintColor = kMint; _mark.contentMode = UIViewContentModeScaleAspectFit;
  [_mark.widthAnchor constraintEqualToConstant:26].active = YES; [_mark.heightAnchor constraintEqualToConstant:26].active = YES;
  _name = Text(@"", Round(17, UIFontWeightSemibold), kText); _name.numberOfLines = 1;
  _ms = Text(@"", Round(13, UIFontWeightBold), kText); [_ms setContentCompressionResistancePriority:1000 forAxis:0];
  _pill = [UIView new]; _pill.layer.cornerRadius = 11; Pin(_ms, _pill, UIEdgeInsetsMake(3, 9, 3, 9));
  _star = [UIImageView new]; _star.contentMode = UIViewContentModeCenter; _star.userInteractionEnabled = YES; [_star.widthAnchor constraintEqualToConstant:44].active = YES; [_star.heightAnchor constraintEqualToConstant:44].active = YES;
  [_star addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapStar)]];
  _star.isAccessibilityElement = YES; _star.accessibilityTraits = UIAccessibilityTraitButton;
  Pin(Stack(NO, 10, @[ _mark, _name, [UIView new], _pill, _star ]), _box, UIEdgeInsetsMake(4, 16, 4, 4));
  return self;
}
- (void)tapStar { _star.transform = CGAffineTransformMakeScale(.5, .5); Spring(.5, 0, .4, ^{ self->_star.transform = CGAffineTransformIdentity; }, nil); if (_onStar) _onStar(); }
- (void)setHighlighted:(BOOL)h animated:(BOOL)a { [super setHighlighted:h animated:a]; Spring(h ? .2 : .45, 0, h ? 1 : .5, ^{ self->_box.transform = h ? CGAffineTransformMakeScale(.965, .965) : CGAffineTransformIdentity; }, nil); }
@end

@interface ProxiesVC () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate, UIDocumentPickerDelegate, UIContextMenuInteractionDelegate>
@end
@implementation ProxiesVC {
  UITableView *_t; UIScrollView *_chips; UIStackView *_chipRow; UITextField *_q; Segments *_seg; Press *_speed; UIButton *_menu; UILabel *_title, *_empty;
  NSArray *_groups; NSDictionary *_d; NSArray<NSString *> *_rows; NSMutableSet *_favs; NSString *_now; BOOL _bySpeed, _jump, _enter; NSTimer *_tm; NSString *_loading;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  __weak ProxiesVC *w = self;
  _favs = [NSMutableSet new]; _jump = _enter = YES;
  _title = Text(@"Proxies", Round(30, UIFontWeightHeavy), kText);
  _speed = [Press title:@"Speed" icon:@"speedometer" tap:nil]; _speed.label.font = Round(15, UIFontWeightSemibold); _speed.layer.cornerRadius = 19; [_speed.heightAnchor constraintEqualToConstant:38].active = YES;
  _menu = [UIButton buttonWithType:UIButtonTypeCustom]; _menu.showsMenuAsPrimaryAction = YES; _menu.accessibilityLabel = @"Speed test and sorting"; Pin(_menu, _speed, UIEdgeInsetsZero);
  Press *rnd = [Press title:nil icon:@"shuffle" tap:^{ [w go:@"/random" body:nil]; }]; rnd.primary = YES; rnd.layer.cornerRadius = 19; rnd.accessibilityLabel = @"Random proxy"; rnd.icon.image = Sym(@"shuffle", 15, UIImageSymbolWeightBold); [rnd.heightAnchor constraintEqualToConstant:38].active = YES; [rnd.widthAnchor constraintEqualToConstant:54].active = YES;
  UIStackView *head = Stack(NO, 10, @[ _title, [UIView new], rnd, _speed ]);
  _chips = [UIScrollView new]; _chips.showsHorizontalScrollIndicator = NO; _chips.clipsToBounds = NO; _chipRow = Stack(NO, 8, @[]);
  Pin(_chipRow, _chips, UIEdgeInsetsZero); [_chipRow.heightAnchor constraintEqualToAnchor:_chips.heightAnchor].active = YES; [_chips.heightAnchor constraintEqualToConstant:44].active = YES;
  _q = [UITextField new]; _q.font = Round(16, UIFontWeightMedium); _q.textColor = kText; _q.tintColor = kMint; _q.keyboardAppearance = UIKeyboardAppearanceDark; _q.returnKeyType = UIReturnKeyDone; _q.autocorrectionType = UITextAutocorrectionTypeNo; _q.clearButtonMode = UITextFieldViewModeWhileEditing; _q.delegate = self;
  _q.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Find a proxy" attributes:@{NSForegroundColorAttributeName : kFaint}];
  [_q addTarget:self action:@selector(filter) forControlEvents:UIControlEventEditingChanged];
  UIImageView *mg = [[UIImageView alloc] initWithImage:Sym(@"magnifyingglass", 16, UIImageSymbolWeightSemibold)]; mg.tintColor = kFaint; [mg setContentHuggingPriority:1000 forAxis:0];
  UIView *box = [UIView new]; box.backgroundColor = Hex(0xFFFFFF, .07); box.layer.cornerRadius = 16; box.layer.cornerCurve = kCACornerCurveContinuous; Pin(Stack(NO, 10, @[ mg, _q ]), box, UIEdgeInsetsMake(0, 14, 0, 10)); [box.heightAnchor constraintEqualToConstant:46].active = YES;
  _seg = [[Segments alloc] initWith:@[ @"All", @"Favorites", @"Recent" ]]; [_seg addTarget:self action:@selector(filterFade) forControlEvents:UIControlEventValueChanged];
  UIStackView *top = Stack(YES, 12, @[ head, _chips, box, _seg ]);
  top.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:top];
  _t = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
  _t.backgroundColor = UIColor.clearColor; _t.separatorStyle = UITableViewCellSeparatorStyleNone; _t.rowHeight = 64; _t.dataSource = self; _t.delegate = self; _t.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag; _t.contentInset = UIEdgeInsetsMake(8, 0, 100, 0); _t.indicatorStyle = UIScrollViewIndicatorStyleWhite; _t.delaysContentTouches = NO;
  [_t registerClass:ProxyCell.class forCellReuseIdentifier:@"c"];
  _empty = Text(@"", Round(15, UIFontWeightMedium), kDim); _empty.textAlignment = NSTextAlignmentCenter; _empty.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:_empty];
  FadeBox *fb = [[FadeBox alloc] initWith:_t]; [self.view insertSubview:fb atIndex:0];
  UILayoutGuide *g = self.view.safeAreaLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[ [top.topAnchor constraintEqualToAnchor:g.topAnchor constant:8], [top.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [top.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18],
    [fb.topAnchor constraintEqualToAnchor:top.bottomAnchor constant:8], [fb.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor], [fb.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor], [fb.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    [_empty.topAnchor constraintEqualToAnchor:_t.topAnchor constant:70], [_empty.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:44], [_empty.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-44] ]];
  [self buildMenu];
}
- (void)appear { [super appear]; _jump = _enter = YES; _d = nil; [self load]; [self loadGroups]; _tm = [NSTimer scheduledTimerWithTimeInterval:1.5 target:self selector:@selector(load) userInfo:nil repeats:YES]; }
- (void)vanish { [super vanish]; [_tm invalidate]; _tm = nil; [_q resignFirstResponder]; }
- (BOOL)textFieldShouldReturn:(UITextField *)t { [t resignFirstResponder]; return YES; }

#pragma mark Lists
- (void)loadGroups {
  Call(@"GET", @"/groups", nil, ^(id j, NSString *e) {
    if (e) return;
    self->_groups = [j sortedArrayUsingDescriptors:@[ [NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(localizedStandardCompare:)] ]];
    [self chips];
  });
}
- (void)chips {
  __weak ProxiesVC *w = self;
  for (UIView *v in _chipRow.arrangedSubviews) [v removeFromSuperview];
  for (NSDictionary *g in _groups) {
    BOOL on = [g[@"active"] boolValue], busy = [g[@"id"] isEqual:_loading];
    Press *p = [Press title:busy ? @"Switching…" : [NSString stringWithFormat:@"%@  %@", g[@"name"], g[@"count"]] icon:nil tap:^{ [w use:g]; }];
    p.label.font = Round(15, UIFontWeightSemibold); p.layer.cornerRadius = 20; p.primary = on || busy;
    [p.heightAnchor constraintEqualToConstant:40].active = YES;
    p.accessibilityIdentifier = g[@"id"]; p.accessibilityHint = @"Hold to rename or delete";
    [p addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    [_chipRow addArrangedSubview:p];
  }
  Press *add = [Press title:_groups.count ? nil : @"Add proxies" icon:@"plus" tap:^{ [w add]; }]; add.layer.cornerRadius = 20; add.accessibilityLabel = @"Add a proxy list"; [add.heightAnchor constraintEqualToConstant:40].active = YES;
  [_chipRow addArrangedSubview:add];
}
- (void)use:(NSDictionary *)g {
  if ([g[@"active"] boolValue] || _loading) return;
  Tick(); _loading = g[@"id"]; [self chips];
  Call(@"POST", @"/group", @{@"id" : g[@"id"]}, ^(id j, NSString *e) {
    self->_loading = nil; self->_jump = self->_enter = YES;
    if (e) Alert(@"This list isn't working", [Cap(e) stringByAppendingString:@".\n\nNothing can leave the phone until a list works or you turn protection off."]); else Toast(@"checkmark.circle.fill", [@"Using " stringByAppendingString:g[@"name"]], kMint);
    [self loadGroups]; [self load];
  });
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)c configurationForMenuAtLocation:(CGPoint)l {
  NSDictionary *g = nil;
  for (NSDictionary *x in _groups) if ([x[@"id"] isEqual:c.view.accessibilityIdentifier]) g = x;
  if (!g) return nil;
  NSString *path = [@"/groups/" stringByAppendingString:g[@"id"]];
  void (^done)(NSString *, NSString *) = ^(NSString *what, NSString *e) { if (e) Alert([@"Couldn't " stringByAppendingString:what], Cap(e)); [self loadGroups]; [self load]; };
  UIAction *r = [UIAction actionWithTitle:@"Rename" image:[UIImage systemImageNamed:@"pencil"] identifier:nil handler:^(id z) { Ask(@"Rename this list", nil, g[@"name"], @"Name", @"Save", UIKeyboardTypeDefault, ^(NSString *s) { Call(@"POST", path, @{@"name" : s}, ^(id j, NSString *e) { done(@"rename", e); }); }); }];
  UIAction *u = [UIAction actionWithTitle:@"Update from its link" image:[UIImage systemImageNamed:@"arrow.clockwise"] identifier:nil handler:^(id z) { Toast(@"arrow.clockwise", @"Updating…", kMint); Call(@"POST", path, @{@"refresh" : @"1"}, ^(id j, NSString *e) { done(@"update", e); }); }];
  UIAction *d = [UIAction actionWithTitle:@"Delete" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(id z) { Confirm([NSString stringWithFormat:@"Delete %@?", g[@"name"]], @"Its proxies are removed from this phone.", @"Delete", YES, ^{ Call(@"DELETE", path, nil, ^(id j, NSString *e) { done(@"delete", e); }); }); }];
  d.attributes = UIMenuElementAttributesDestructive;
  return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *s) { return [UIMenu menuWithTitle:@"" children:[g[@"link"] boolValue] ? @[ r, u, d ] : @[ r, d ]]; }];
}
- (void)add {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Add proxies" message:@"host:port, host:port:user:pass, user:pass@host:port, http://, socks5:// and sing-box JSON all work." preferredStyle:UIAlertControllerStyleActionSheet];
  [a addAction:[UIAlertAction actionWithTitle:@"Choose a file" style:UIAlertActionStyleDefault handler:^(id z) { UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeItem ] asCopy:YES]; p.delegate = self; [TopVC() presentViewController:p animated:YES completion:nil]; }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Add from a link" style:UIAlertActionStyleDefault handler:^(id z) { Ask(@"Link to a proxy list", nil, @"", @"https://", @"Next", UIKeyboardTypeURL, ^(NSString *u) { [self import:@{@"url" : u} name:[NSURL URLWithString:u].host ?: @""]; }); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Paste from clipboard" style:UIAlertActionStyleDefault handler:^(id z) { NSString *s = UIPasteboard.generalPasteboard.string; if (!s.length) { Toast(@"doc.on.clipboard", @"The clipboard is empty", kAmber); return; } [self import:@{@"data" : s} name:@""]; }]];
  [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
  [TopVC() presentViewController:a animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)u {
  NSString *s = [NSString stringWithContentsOfURL:u.firstObject encoding:NSUTF8StringEncoding error:nil];
  if (!s) { Alert(@"Couldn't read that file", @"It needs to be a text or JSON file."); return; }
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, .5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self import:@{@"data" : s} name:u.firstObject.lastPathComponent.stringByDeletingPathExtension]; });
}
- (void)import:(NSDictionary *)what name:(NSString *)name {
  Ask(@"Name this list", nil, name, @"Name", @"Add", UIKeyboardTypeDefault, ^(NSString *n) {
    NSMutableDictionary *m = [what mutableCopy]; m[@"name"] = n;
    Call(@"POST", @"/groups", m, ^(id j, NSString *e) { if (e) Alert(@"Couldn't add this list", Cap(e)); else Toast(@"checkmark.circle.fill", [NSString stringWithFormat:@"Added %@ proxies", j[@"count"]], kMint); [self loadGroups]; [self load]; });
  });
}

#pragma mark Proxies
- (void)buildMenu {
  __weak ProxiesVC *w = self;
  BOOL busy = [_d[@"testing"] intValue] > 0;
  UIAction *t1 = [UIAction actionWithTitle:@"Test the ones on screen" image:[UIImage systemImageNamed:@"speedometer"] identifier:nil handler:^(id x) { [w testShown]; }], *t2 = [UIAction actionWithTitle:@"Test all in this view" image:[UIImage systemImageNamed:@"square.stack.3d.up"] identifier:nil handler:^(id x) { [w testAll]; }];
  UIAction *t3 = [UIAction actionWithTitle:@"Stop testing" image:[UIImage systemImageNamed:@"stop.circle"] identifier:nil handler:^(id x) { [w test:@[]]; }], *f = [UIAction actionWithTitle:@"Switch to the fastest of 10" image:[UIImage systemImageNamed:@"hare"] identifier:nil handler:^(id x) { Toast(@"hare.fill", @"Testing 10 proxies…", kMint); [w go:@"/fastest" body:nil]; }];
  UIAction *s = [UIAction actionWithTitle:@"Sort by speed" image:nil identifier:nil handler:^(id x) { [w toggleSort]; }]; s.state = _bySpeed ? UIMenuElementStateOn : UIMenuElementStateOff;
  _menu.menu = [UIMenu menuWithTitle:@"" children:@[ [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:busy ? @[ t3 ] : @[ t1, t2, f ]], s ]];
  _speed.label.text = busy ? @"Testing…" : @"Speed"; _speed.primary = busy;
}
- (void)toggleSort { _bySpeed = !_bySpeed; [self buildMenu]; [self filterFade]; }
- (void)load {
  Call(@"GET", @"/proxies", nil, ^(id j, NSString *e) {
    if (e) { self->_empty.text = e; return; }
    if ([j isEqual:self->_d]) return;
    BOOL busy = ([j[@"testing"] intValue] > 0) != ([self->_d[@"testing"] intValue] > 0);
    self->_d = j; self->_now = j[@"now"]; self->_favs = [NSMutableSet setWithArray:j[@"favs"] ?: @[]];
    if (busy) [self buildMenu];
    [self filter];
    if (self->_jump) { self->_jump = NO; [self scroll:NO]; }
    if (self->_enter && self.view.window) { self->_enter = NO; [self cascade]; }
  });
}
- (void)cascade { // rows fly in one after the other
  if (UIAccessibilityIsReduceMotionEnabled()) return;
  [_t layoutIfNeeded];
  NSArray *v = [_t.visibleCells sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : NSOrderedDescending; }];
  [v enumerateObjectsUsingBlock:^(UITableViewCell *c, NSUInteger i, BOOL *s) { c.contentView.alpha = 0; c.contentView.transform = CGAffineTransformMakeTranslation(0, 36); Spring(.6, .03 * i, .8, ^{ c.contentView.alpha = 1; c.contentView.transform = CGAffineTransformIdentity; }, nil); }];
}
- (void)scroll:(BOOL)anim { NSUInteger i = [_rows indexOfObject:_now ?: @""]; if (i != NSNotFound) [_t scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:i < 4 ? UITableViewScrollPositionNone : UITableViewScrollPositionMiddle animated:anim]; }
- (void)filterFade { [UIView transitionWithView:_t duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{ [self filter]; } completion:nil]; }
- (void)filter {
  NSArray *a = _d[@"tags"] ?: @[];
  NSInteger k = _seg.index;
  if (k == 1) a = [a filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF IN %@", _favs]];
  if (k == 2) { NSSet *all = [NSSet setWithArray:a]; a = [_d[@"recent"] ?: @[] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF IN %@", all]]; }
  if (_q.text.length) a = [a filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF CONTAINS[cd] %@", _q.text]];
  if (_bySpeed) { NSDictionary *d = _d[@"delays"]; long (^rank)(NSString *) = ^long(NSString *t) { int ms = [d[t] intValue]; return ms > 0 ? ms : ms < 0 ? 2000000 : 1000000; }; a = [a sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSString *x, NSString *y) { return [@(rank(x)) compare:@(rank(y))]; }]; }
  _rows = a;
  _empty.text = a.count || !_d ? @"" : ![_d[@"tags"] count] ? @"Tap + to add your proxies from a file, a link or the clipboard." : k == 1 ? @"Tap a star to keep a proxy here. Settings can limit Random and the volume shortcut to favorites." : @"Nothing found.";
  [_t reloadData];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _rows.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
  ProxyCell *c = [t dequeueReusableCellWithIdentifier:@"c" forIndexPath:p];
  NSString *n = _rows[p.row];
  int ms = [_d[@"delays"][n] intValue];
  BOOL now = [n isEqual:_now], fav = [_favs containsObject:n];
  c.name.text = n; c.mark.hidden = !now;
  c.box.backgroundColor = now ? Hex(0x3DF09A, .13) : kCard; c.box.layer.borderColor = now ? Hex(0x3DF09A, .55).CGColor : Hex(0xFFFFFF, .06).CGColor;
  UIColor *k = ms < 0 ? kRed : ms < 800 ? kMint : ms < 2000 ? kAmber : Hex(0xFF9A6B, 1);
  c.pill.hidden = !ms; c.pill.backgroundColor = [k colorWithAlphaComponent:.15]; c.ms.textColor = k; c.ms.text = ms > 0 ? [NSString stringWithFormat:@"%d ms", ms] : @"No answer";
  c.star.image = Sym(fav ? @"star.fill" : @"star", 17, UIImageSymbolWeightSemibold); c.star.tintColor = fav ? Hex(0xFFD24D, 1) : Hex(0xFFFFFF, .22); c.star.accessibilityLabel = fav ? @"Remove from favorites" : @"Add to favorites";
  __weak ProxiesVC *w = self;
  c.onStar = ^{ [w star:n]; };
  c.accessibilityLabel = n;
  return c;
}
- (void)star:(NSString *)n {
  BOOL on = ![_favs containsObject:n];
  if (on) [_favs addObject:n]; else [_favs removeObject:n];
  Tick();
  if (_seg.index == 1) [self filterFade]; else [_t reloadData];
  Call(@"POST", @"/fav", @{@"tag" : n, @"on" : on ? @"1" : @"0"}, ^(id j, NSString *e) { [self load]; });
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p { [self go:@"/select" body:@{@"tag" : _rows[p.row]}]; }
- (void)go:(NSString *)path body:(id)b {
  Call(@"POST", path, b, ^(id j, NSString *e) {
    if (e) { Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber); return; }
    Tick();
    self->_now = j[@"proxy"];
    [UIView transitionWithView:self->_t duration:.22 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:^{ [self->_t reloadData]; } completion:nil];
    if (!b) { [self scroll:YES]; Toast(@"checkmark.circle.fill", [@"Now using " stringByAppendingString:self->_now ?: @""], kMint); }
  });
}
- (void)test:(NSArray *)tags { Call(@"POST", @"/test", @{@"tags" : tags}, ^(id j, NSString *e) { if (e) Toast(@"exclamationmark.triangle.fill", Cap(e), kAmber); [self load]; }); }
- (void)testShown { NSMutableArray *a = [NSMutableArray new]; for (NSIndexPath *p in _t.indexPathsForVisibleRows) [a addObject:_rows[p.row]]; if (a.count) [self test:a]; }
- (void)testAll { NSArray *all = _rows; if (all.count < 60) { [self test:all]; return; } Confirm([NSString stringWithFormat:@"Test %lu proxies?", (unsigned long)all.count], [NSString stringWithFormat:@"This uses about %@ of your proxy data.", Bytes(all.count * 7000LL)], @"Test", NO, ^{ [self test:all]; }); }
@end
