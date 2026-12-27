#import <UIKit/UIKit.h>

UIColor *Hex(uint32_t rgb, CGFloat a);
#define kMint Hex(0x3DF09A, 1)
#define kTeal Hex(0x0FB8A6, 1)
#define kAmber Hex(0xFFB84D, 1)
#define kRed Hex(0xFF6464, 1)
#define kInk Hex(0x06100D, 1)
#define kText UIColor.whiteColor
#define kDim Hex(0xFFFFFF, .58)
#define kFaint Hex(0xFFFFFF, .32)
#define kCard Hex(0xFFFFFF, .065)

UIFont *Round(CGFloat size, UIFontWeight w);
UILabel *Text(NSString *s, UIFont *f, UIColor *c);
UIImage *Sym(NSString *name, CGFloat size, UIImageSymbolWeight w);
UIStackView *Stack(BOOL vertical, CGFloat spacing, NSArray *views);
void Pin(UIView *v, UIView *to, UIEdgeInsets i);
void Spring(NSTimeInterval d, NSTimeInterval delay, CGFloat damping, void (^a)(void), void (^done)(void));
void Toast(NSString *icon, NSString *text, UIColor *c);
void Slide(UILabel *l, NSString *s, NSInteger dir); // new text comes in from the right (1), the left (-1) or fades in (0)

@interface Card : UIView // translucent panel with a hairline edge
- (instancetype)initWith:(UIView *)content pad:(UIEdgeInsets)p;
@end
typedef NS_ENUM(NSInteger, Kick) { KickNone, KickLeft, KickRight, KickSpin };
@interface Press : UIControl // button that gives under the finger
@property(nonatomic) Kick kick; // what its icon does on a tap
@property(nonatomic, readonly) UILabel *label;
@property(nonatomic, readonly) UIImageView *icon;
@property(nonatomic) BOOL primary; // gradient fill
@property(nonatomic, copy) void (^tap)(void);
+ (instancetype)title:(NSString *)t icon:(NSString *)i tap:(void (^)(void))tap;
@end
@interface FadeBox : UIView // scrolling content fades out under the header
- (instancetype)initWith:(UIView *)v;
@property(nonatomic) CGFloat top; // height of the fade
@property(nonatomic) CGFloat low; // where the fade at the bottom starts
@end
@interface Segments : UIControl // tabs with a sliding pill
@property(nonatomic) NSInteger index;
- (instancetype)initWith:(NSArray<NSString *> *)titles;
@end
@interface Roll : UIView // text whose characters roll over when they change
@property(nonatomic) UIFont *font;
@property(nonatomic, copy) NSString *text;
@property(nonatomic) BOOL centered;
@end
@interface Spark : UIView // live graph
- (void)push:(double)down up:(double)up;
- (void)clear;
@end
typedef NS_ENUM(NSInteger, OrbState) { OrbOff, OrbBusy, OrbOn, OrbBad };
typedef NS_ENUM(NSInteger, OrbHop) { HopUp, HopNext, HopPrevious, HopSpin };
@interface Orb : UIControl // the power button with the cricket in it
@property(nonatomic) OrbState mode;
- (void)hop:(OrbHop)k;
- (void)burst;
@end
@interface Aurora : UIView // slow moving light behind everything
- (void)tint:(UIColor *)a and:(UIColor *)b;
@end
