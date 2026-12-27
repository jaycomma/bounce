#import "Common.h"

// The sheet for adding a list: type or paste it, or take it from a file or a
// link. It says how many proxies it found before anything is added.
@interface AddVC () <UITextViewDelegate, UITextFieldDelegate, UIDocumentPickerDelegate>
@end
@implementation AddVC {
  UIScrollView *_sv; UITextField *_name; UITextView *_text; UILabel *_hint, *_found; UIImageView *_mark; UIView *_box; Segments *_kind; Press *_go;
  NSDictionary *_src; int _n, _turn;
}
static UIView *Field(UIView *v, CGFloat h, UIEdgeInsets i) {
  UIView *b = [UIView new]; b.backgroundColor = Hex(0xFFFFFF, .07); b.layer.cornerRadius = 18; b.layer.cornerCurve = kCACornerCurveContinuous; b.layer.borderWidth = 1; b.layer.borderColor = Hex(0xFFFFFF, .07).CGColor;
  Pin(v, b, i); [b.heightAnchor constraintEqualToConstant:h].active = YES;
  return b;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
  __weak AddVC *w = self;
  Aurora *sky = [[Aurora alloc] initWithFrame:self.view.bounds]; [sky tint:kMint and:Hex(0x12A5C9, 1)]; Pin(sky, self.view, UIEdgeInsetsZero);

  Press *x = [Press title:nil icon:@"xmark" tap:^{ [w dismissViewControllerAnimated:YES completion:nil]; }]; x.accessibilityLabel = @"Close"; x.layer.cornerRadius = 18; x.icon.image = Sym(@"xmark", 14, UIImageSymbolWeightBold);
  [x.widthAnchor constraintEqualToConstant:46].active = YES; [x.heightAnchor constraintEqualToConstant:36].active = YES;
  UIStackView *head = Stack(NO, 10, @[ Text(@"Add proxies", Round(26, UIFontWeightHeavy), kText), [UIView new], x ]);

  NSMutableArray *from = [NSMutableArray new];
  for (NSArray *o in @[ @[ @"Paste", @"doc.on.clipboard", @"paste" ], @[ @"File", @"folder.fill", @"file" ], @[ @"Link", @"link", @"link" ] ]) {
    Press *p = [Press title:o[0] icon:o[1] tap:^{ AddVC *s = w; if ([o[2] isEqual:@"paste"]) [s paste]; else if ([o[2] isEqual:@"file"]) [s file]; else [s link]; }];
    p.label.font = Round(15, UIFontWeightSemibold); p.icon.image = Sym(o[1], 15, UIImageSymbolWeightSemibold); p.layer.cornerRadius = 18; [p.heightAnchor constraintEqualToConstant:48].active = YES;
    [from addObject:p];
  }
  UIStackView *src = Stack(NO, 10, from); src.distribution = UIStackViewDistributionFillEqually;

  _text = [UITextView new]; _text.backgroundColor = UIColor.clearColor; _text.textColor = kText; _text.tintColor = kMint; _text.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightMedium];
  _text.autocapitalizationType = UITextAutocapitalizationTypeNone; _text.autocorrectionType = UITextAutocorrectionTypeNo; _text.spellCheckingType = UITextSpellCheckingTypeNo; _text.smartDashesType = UITextSmartDashesTypeNo; _text.smartQuotesType = UITextSmartQuotesTypeNo; _text.smartInsertDeleteType = UITextSmartInsertDeleteTypeNo;
  _text.keyboardType = UIKeyboardTypeASCIICapable; _text.keyboardAppearance = UIKeyboardAppearanceDark; _text.delegate = self; _text.textContainerInset = UIEdgeInsetsMake(13, 10, 13, 10); _text.accessibilityLabel = @"Proxies, one per line";
  _box = Field(_text, 132, UIEdgeInsetsZero);
  _hint = Text(@"One proxy per line, like\nproxy.example.com:8080:user:pass", [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightMedium], kFaint); _hint.translatesAutoresizingMaskIntoConstraints = NO; [_box addSubview:_hint];
  [NSLayoutConstraint activateConstraints:@[ [_hint.topAnchor constraintEqualToAnchor:_box.topAnchor constant:13], [_hint.leadingAnchor constraintEqualToAnchor:_box.leadingAnchor constant:15], [_hint.trailingAnchor constraintEqualToAnchor:_box.trailingAnchor constant:-12] ]];
  _mark = [[UIImageView alloc] initWithImage:Sym(@"list.bullet", 15, UIImageSymbolWeightSemibold)]; _mark.tintColor = kDim; [_mark setContentHuggingPriority:1000 forAxis:0]; [_mark setContentCompressionResistancePriority:1000 forAxis:0];
  _found = Text(@"", Round(14, UIFontWeightSemibold), kDim);
  UIStackView *res = Stack(NO, 8, @[ _mark, _found ]); _found.numberOfLines = 2;

  _kind = [[Segments alloc] initWith:@[ @"HTTP", @"SOCKS5" ]]; [_kind addTarget:self action:@selector(check) forControlEvents:UIControlEventValueChanged]; [_kind.widthAnchor constraintEqualToConstant:168].active = YES;
  UILabel *kt = Text(@"Lines without a type are", Round(14, UIFontWeightMedium), kDim); kt.adjustsFontSizeToFitWidth = YES; kt.minimumScaleFactor = .8;
  UIStackView *kinds = Stack(NO, 8, @[ kt, [UIView new], _kind ]);

  _name = [UITextField new]; _name.font = Round(16, UIFontWeightMedium); _name.textColor = kText; _name.tintColor = kMint; _name.keyboardAppearance = UIKeyboardAppearanceDark; _name.returnKeyType = UIReturnKeyDone; _name.delegate = self; _name.clearButtonMode = UITextFieldViewModeWhileEditing;
  _name.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"Name this list" attributes:@{NSForegroundColorAttributeName : kFaint}];

  _go = [Press title:@"Add" icon:nil tap:^{ [w go]; }]; _go.primary = YES; _go.enabled = NO; [_go.heightAnchor constraintEqualToConstant:54].active = YES;

  // the formats
  NSMutableArray *rows = [NSMutableArray new];
  for (NSArray *f in @[ @[ @"host:port", @"" ], @[ @"host:port:user:pass", @"" ], @[ @"user:pass@host:port", @"" ], @[ @"user:pass:host:port", @"" ], @[ @"host:port@user:pass", @"" ], @[ @"http://user:pass@host:port", @"HTTP" ], @[ @"https://user:pass@host:port", @"HTTP with TLS" ], @[ @"socks5://user:pass@host:port", @"SOCKS5" ], @[ @"socks5://host:port#Home", @"with a name" ], @[ @"# anything", @"skipped" ] ]) {
    UILabel *l = Text(f[0], [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightMedium], Hex(0xFFFFFF, .86)), *r = Text(f[1], Round(12, UIFontWeightSemibold), kMint);
    l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = .75; [r setContentCompressionResistancePriority:1000 forAxis:0]; [r setContentHuggingPriority:1000 forAxis:0];
    [rows addObject:Stack(NO, 8, @[ l, r ])];
  }
  [rows addObject:Text(@"Commas or spaces instead of colons work too, and so does a sing-box JSON file with http and socks outbounds.", Round(13, UIFontWeightMedium), kDim)];
  UIStackView *fs = Stack(YES, 7, rows); [fs setCustomSpacing:11 afterView:rows[rows.count - 2]];
  UIStackView *help = Stack(YES, 9, @[ Text(@"What a list can look like", Round(16, UIFontWeightBold), kText), [[Card alloc] initWith:fs pad:UIEdgeInsetsMake(14, 16, 14, 16)] ]);

  UIStackView *all = Stack(YES, 12, @[ head, src, _box, res, kinds, Field(_name, 50, UIEdgeInsetsMake(0, 16, 0, 10)), _go, help ]);
  [all setCustomSpacing:16 afterView:head]; [all setCustomSpacing:8 afterView:_box]; [all setCustomSpacing:22 afterView:_go];
  _sv = [UIScrollView new]; _sv.showsVerticalScrollIndicator = NO; _sv.delaysContentTouches = NO; _sv.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive; _sv.alwaysBounceVertical = YES;
  Pin(_sv, self.view, UIEdgeInsetsZero);
  all.translatesAutoresizingMaskIntoConstraints = NO; [_sv addSubview:all];
  UILayoutGuide *g = _sv.contentLayoutGuide;
  [NSLayoutConstraint activateConstraints:@[ [all.topAnchor constraintEqualToAnchor:g.topAnchor constant:20], [all.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-20], [all.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20], [all.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20], [all.widthAnchor constraintEqualToAnchor:_sv.frameLayoutGuide.widthAnchor constant:-40] ]];
  [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keys:) name:UIKeyboardWillChangeFrameNotification object:nil];
  [self show:nil error:nil];
}
- (void)keys:(NSNotification *)n {
  CGRect k = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
  _sv.contentInset = _sv.scrollIndicatorInsets = UIEdgeInsetsMake(0, 0, MAX(0, CGRectGetMaxY(self.view.bounds) - k.origin.y - self.view.safeAreaInsets.bottom), 0);
}
- (BOOL)textFieldShouldReturn:(UITextField *)t { [t resignFirstResponder]; return YES; }

// Where the list comes from. Long files are kept out of the text box.
- (void)use:(NSDictionary *)src shown:(NSString *)s name:(NSString *)n {
  _src = src; _text.text = s; _text.editable = src == nil; _hint.hidden = s.length > 0;
  if (n.length && !_name.text.length) _name.text = n;
  [self check];
}
- (void)load:(NSString *)s name:(NSString *)n { if (s.length > 60000) [self use:@{@"data" : s} shown:[NSString stringWithFormat:@"%@\n%@", n.length ? n : @"Clipboard", Bytes(s.length)] name:n]; else [self use:nil shown:s name:n]; }
- (void)paste {
  Tick();
  NSString *s = UIPasteboard.generalPasteboard.string;
  if (!s.length) { Toast(@"doc.on.clipboard", @"The clipboard is empty", kAmber); return; }
  NSString *t = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; NSURL *u = [t hasPrefix:@"http"] && ![t containsString:@"\n"] ? [NSURL URLWithString:t] : nil;
  if (u.host && !u.port && u.path.length > 1) [self use:@{@"url" : t} shown:t name:u.host]; // a link to a list
  else [self load:s name:@""];
}
- (void)file { UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeItem ] asCopy:YES]; p.delegate = self; [self presentViewController:p animated:YES completion:nil]; }
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)u {
  NSString *s = [NSString stringWithContentsOfURL:u.firstObject encoding:NSUTF8StringEncoding error:nil] ?: [NSString stringWithContentsOfURL:u.firstObject encoding:NSWindowsCP1252StringEncoding error:nil];
  if (!s.length) { [self show:nil error:@"That file has no text in it"]; return; }
  [self load:s name:u.firstObject.lastPathComponent.stringByDeletingPathExtension];
}
- (void)link { Ask(@"Link to a proxy list", @"You can update the list from this link later.", @"", @"https://", @"Next", UIKeyboardTypeURL, ^(NSString *u) { u = [u stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (u.length) [self use:@{@"url" : u} shown:u name:[NSURL URLWithString:u].host ?: @""]; }); }
- (void)textViewDidChange:(UITextView *)t {
  _hint.hidden = t.text.length > 0;
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(check) object:nil];
  [self performSelector:@selector(check) withObject:nil afterDelay:.35];
}

- (NSMutableDictionary *)body {
  NSMutableDictionary *m = [_src ?: @{@"data" : _text.text ?: @""} mutableCopy];
  m[@"type"] = _kind.index ? @"socks" : @"http";
  return m;
}
- (void)check {
  int turn = ++_turn;
  if (!_src && ![_text.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) { [self show:nil error:nil]; return; }
  if (_src[@"url"]) { _found.text = @"Opening the link…"; _found.textColor = kDim; _go.enabled = NO; }
  Call(@"POST", @"/parse", [self body], ^(id j, NSString *e) { if (turn == self->_turn) [self show:e ? nil : j error:e]; });
}
- (void)show:(NSDictionary *)j error:(NSString *)e {
  int n = [j[@"count"] intValue], bad = [j[@"skipped"] intValue], socks = [j[@"socks"] intValue];
  NSString *t = @"Nothing added yet", *icon = @"list.bullet"; UIColor *c = kDim;
  if (e) { t = [Cap(e) stringByAppendingString:@"."]; icon = @"exclamationmark.triangle.fill"; c = kAmber; }
  else if (j) {
    NSString *lines = [[j[@"lines"] valueForKey:@"description"] componentsJoinedByString:@", "];
    NSString *skip = bad == 0 ? @"" : bad <= 3 ? [NSString stringWithFormat:@" Can't read line %@, so %@ will be skipped.", lines, bad == 1 ? @"it" : @"they"] : [NSString stringWithFormat:@" %d lines can't be read and will be skipped, such as %@.", bad, lines];
    t = n ? [NSString stringWithFormat:@"%d %@%@ found.%@", n, !socks ? @"HTTP " : socks == n ? @"SOCKS5 " : @"", n == 1 ? @"proxy" : @"proxies", skip] : @"Can't read any of these lines. The formats are below.";
    icon = !n || bad ? @"exclamationmark.triangle.fill" : @"checkmark.circle.fill"; c = !n || bad ? kAmber : kMint;
  }
  BOOL good = n > 0 && n != _n; _n = n;
  Slide(_found, t, 0); _found.textColor = c; _mark.image = Sym(icon, 15, UIImageSymbolWeightSemibold); _mark.tintColor = c;
  if (good) { _mark.transform = CGAffineTransformMakeScale(.4, .4); Spring(.5, 0, .4, ^{ self->_mark.transform = CGAffineTransformIdentity; }, nil); }
  [UIView animateWithDuration:.3 animations:^{ self->_box.layer.borderColor = (n ? Hex(0x3DF09A, .5) : Hex(0xFFFFFF, .07)).CGColor; }];
  _go.enabled = n > 0; Slide(_go.label, n ? [NSString stringWithFormat:@"Add %d %@", n, n == 1 ? @"proxy" : @"proxies"] : @"Add", 0); _go.accessibilityLabel = _go.label.text;
}
- (void)go {
  [self.view endEditing:YES];
  NSMutableDictionary *m = [self body]; m[@"name"] = _name.text ?: @"";
  _go.enabled = NO; Slide(_go.label, @"Adding…", 0);
  Call(@"POST", @"/groups", m, ^(id j, NSString *e) {
    if (e) { [self show:nil error:e]; return; }
    Thump();
    void (^d)(NSDictionary *) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{ if (d) d(j); }];
  });
}
@end
