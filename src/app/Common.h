#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "Theme.h"

typedef void (^Done)(id json, NSString *err);

// Talks to the root service on 127.0.0.1. The callback runs on the main thread.
void Call(NSString *method, NSString *path, id body, Done done);
NSString *Cap(NSString *s);
NSString *Bytes(long long n);
void Alert(NSString *title, NSString *message);
void Confirm(NSString *title, NSString *message, NSString *button, BOOL red, void (^then)(void));
void Ask(NSString *title, NSString *message, NSString *text, NSString *hint, NSString *button, UIKeyboardType k, void (^then)(NSString *));
UIViewController *TopVC(void);
void Tick(void);
#ifdef SNAP
extern NSString *Demo; // test builds only: made-up data for pictures. Holds the phase to show
#endif
void Thump(void);

// The four tabs. Each one is told when it appears and disappears.
@interface TabVC : UIViewController
@property(nonatomic) BOOL live;
- (void)appear;
- (void)vanish;
@end
@interface HomeVC : TabVC
- (void)poll;
- (void)toggle;
- (void)step:(NSString *)path;
@end
@interface ProxiesVC : TabVC
- (void)testShown;
- (void)add;
@end
@interface AddVC : UIViewController // the sheet for adding a list
@property(nonatomic, copy) void (^done)(NSDictionary *added);
@end
@interface ActivityVC : TabVC
- (void)showTab:(NSInteger)i;
@end
@interface SettingsVC : TabVC
@property(nonatomic, readonly) UITableView *table;
@end
@interface RootVC : UIViewController
@property(nonatomic, readonly) TabVC *current;
- (void)go:(NSInteger)i;
- (void)tint:(UIColor *)a and:(UIColor *)b;
@end
