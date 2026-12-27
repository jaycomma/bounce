#import <AudioToolbox/AudioToolbox.h>
#import <Foundation/Foundation.h>
#import <UserNotifications/UserNotifications.h>
#include <dlfcn.h>
#include <pthread.h>
#include "buttons.h"

extern void goButton(int usage);

typedef void *Client, *Event;
static Client (*mkClient)(CFAllocatorRef, int, CFDictionaryRef);
static void (*setMatch)(Client, CFArrayRef);
static CFArrayRef (*copyServices)(Client);
static void (*schedule)(Client, CFRunLoopRef, CFStringRef);
static void (*onEvent)(Client, void (*)(void *, void *, void *, Event), void *, void *);
static int (*evType)(Event);
static long (*evInt)(Event, uint32_t);

@interface NSObject (AVSystemController)
+ (id)sharedAVSystemController;
- (BOOL)getActiveCategoryVolume:(float *)v andName:(NSString **)n;
- (BOOL)setActiveCategoryVolumeTo:(float)v;
- (BOOL)setAttribute:(id)v forKey:(NSString *)k error:(NSError **)e;
@end
@interface UNUserNotificationCenter (Private)
- (instancetype)initWithBundleIdentifier:(NSString *)b;
@end

static volatile int gOn, gDevices;
static id gAV;
// Recent volume levels, so a shortcut can undo exactly its own two presses.
static struct { CFAbsoluteTime t; float v; } gVol[64];
static int gVolN;
static NSString *gCat;
static pthread_mutex_t gLock = PTHREAD_MUTEX_INITIALIZER;

static void remember(void) {
  float v = -1; NSString *c = nil;
  if (![gAV getActiveCategoryVolume:&v andName:&c] || v < 0) return;
  pthread_mutex_lock(&gLock);
  if (gCat && c && ![gCat isEqual:c]) gVolN = 0; // ringer and media are separate volumes
  gCat = c;
  int last = (gVolN + 63) % 64;
  if (!gVolN || gVol[last].v != v) { gVol[gVolN % 64].t = CFAbsoluteTimeGetCurrent(); gVol[gVolN % 64].v = v; gVolN++; }
  pthread_mutex_unlock(&gLock);
}
static void volumeChanged(CFNotificationCenterRef c, void *o, CFNotificationName n, const void *x, CFDictionaryRef i) { @autoreleasepool { remember(); } }

static void event(void *t, void *r, void *s, Event e) {
  if (!gOn || evType(e) != 3) return; // 3 = key
  if (evInt(e, (3 << 16) | 2) != 1) return; // presses only, not releases
  goButton(evInt(e, 3 << 16) == 0x0C ? (int)evInt(e, (3 << 16) | 1) : 0);
}

static void setup(void) { // on the main thread
  void *h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
  mkClient = dlsym(h, "IOHIDEventSystemClientCreateWithType"); setMatch = dlsym(h, "IOHIDEventSystemClientSetMatchingMultiple");
  copyServices = dlsym(h, "IOHIDEventSystemClientCopyServices"); schedule = dlsym(h, "IOHIDEventSystemClientScheduleWithRunLoop");
  onEvent = dlsym(h, "IOHIDEventSystemClientRegisterEventCallback"); evType = dlsym(h, "IOHIDEventGetType"); evInt = dlsym(h, "IOHIDEventGetIntegerValue");
  if (!mkClient || !setMatch || !copyServices || !schedule || !onEvent || !evType || !evInt) return;
  Client c = mkClient(NULL, 1 /* monitor */, NULL);
  if (!c) return;
  NSArray *m = @[ @{@"PrimaryUsagePage" : @11, @"PrimaryUsage" : @1}, @{@"PrimaryUsagePage" : @12, @"PrimaryUsage" : @1} ]; // phone buttons, headset buttons
  setMatch(c, (__bridge CFArrayRef)m);
  NSArray *s = CFBridgingRelease(copyServices(c)); gDevices = (int)s.count;
  onEvent(c, event, NULL, NULL);
  schedule(c, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
  dlopen("/System/Library/PrivateFrameworks/Celestial.framework/Celestial", RTLD_NOW);
  gAV = [NSClassFromString(@"AVSystemController") sharedAVSystemController];
  NSString *name = @"AVSystemController_SystemVolumeDidChangeNotification";
  [gAV setAttribute:@[ name ] forKey:@"AVSystemController_SubscribeToNotificationsAttribute" error:nil];
  CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), &gVol, volumeChanged, (__bridge CFStringRef)name, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
  remember();
}

void pg_main(void) {
  CFRunLoopSourceContext c = {0};
  CFRunLoopAddSource(CFRunLoopGetMain(), CFRunLoopSourceCreate(NULL, 0, &c), kCFRunLoopDefaultMode); // keeps the loop alive
  for (;;) @autoreleasepool { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 3600, false); }
}

void pg_buttons(int on) {
  static dispatch_once_t once;
  gOn = on;
  if (on) dispatch_once(&once, ^{ dispatch_async(dispatch_get_main_queue(), ^{ setup(); }); });
}
int pg_button_devices(void) { return gDevices; }

void pg_volume_restore(double ago) {
  @autoreleasepool {
    remember();
    CFAbsoluteTime t = CFAbsoluteTimeGetCurrent() - ago;
    float v = -1;
    pthread_mutex_lock(&gLock);
    for (int i = gVolN - 1; i >= 0 && i > gVolN - 64; i--) if (gVol[i % 64].t <= t) { v = gVol[i % 64].v; break; }
    pthread_mutex_unlock(&gLock);
    if (v >= 0) [gAV setActiveCategoryVolumeTo:v];
  }
}

void pg_buzz(int ok) {
  AudioServicesPlaySystemSound(ok ? 1520 : 1521); // one firm tap, or three weak ones
}

void pg_banner(const char *title, const char *text) {
  @autoreleasepool {
    @try {
      static UNUserNotificationCenter *c;
      static dispatch_once_t once;
      dispatch_once(&once, ^{ c = [[UNUserNotificationCenter alloc] initWithBundleIdentifier:@"com.bouncetweak.bounce"]; });
      UNMutableNotificationContent *n = [UNMutableNotificationContent new];
      n.title = @(title); n.body = @(text);
      [c addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"switch" content:n trigger:nil] withCompletionHandler:^(NSError *e) { if (e) fprintf(stderr, "banner: %s\n", e.description.UTF8String); }];
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{ [c removeDeliveredNotificationsWithIdentifiers:@[ @"switch" ]]; });
    } @catch (NSException *e) { fprintf(stderr, "banner: %s\n", e.reason.UTF8String); }
  }
}
