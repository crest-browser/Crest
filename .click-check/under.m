// Test only: says what lies under each press, before, during and after Crest's own handling.
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
static NSEvent *current; static BOOL busy; static int layouts;
static void say(NSString *s) { FILE *f = fopen(getenv("UNDER_LOG"), "a"); fprintf(f, "LOOK %s\n", s.UTF8String); fclose(f); }
static NSString *chain(NSEvent *e) {
    NSWindow *w = e.window; if (!w) return @"no window";
    NSView *c = w.contentView; NSPoint p = c.superview ? [c.superview convertPoint:e.locationInWindow fromView:nil] : e.locationInWindow;
    NSView *h = [c hitTest:p]; NSMutableString *s = [NSMutableString string]; int n = 0;
    for (NSView *v = h; v && n < 7; v = v.superview, n++) { NSString *k = NSStringFromClass(v.class); [s appendFormat:@"%@ < ", k.length > 70 ? [k substringToIndex:70] : k]; }
    return h ? s : @"nothing";
}
@interface NSWindow (Under) - (void)under_layout; @end
@implementation NSWindow (Under)
- (void)under_layout {
    NSEvent *e = current;
    if (!e || busy || self != e.window || layouts > 0) { [self under_layout]; return; }
    NSString *caller = @"?"; for (NSString *f in NSThread.callStackSymbols) if ([f containsString:@"Observers"] || [f containsString:@"Monitor"]) caller = @"in a monitor";
    layouts++; busy = YES; say([@"  before layout: " stringByAppendingString:[NSString stringWithFormat:@"%@ %@", caller, chain(e)]]);
    [self under_layout]; say([@"  after layout: " stringByAppendingString:chain(e)]);
    if (getenv("UNDER_TURNS")) {
        [CATransaction flush]; say([@"  after flush: " stringByAppendingString:chain(e)]);
        for (int i = 1; i < 5; i++) { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0, true); say([NSString stringWithFormat:@"  after turn %d: %@", i, chain(e)]); }
    }
    busy = NO;
}
@end
@interface NSApplication (Under) - (void)under_send:(NSEvent *)e; @end
@implementation NSApplication (Under)
- (void)under_send:(NSEvent *)e {
    BOOL press = e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeRightMouseDown || e.type == NSEventTypeOtherMouseDown;
    BOOL end = e.type == NSEventTypeLeftMouseUp || e.type == NSEventTypeRightMouseUp || e.type == NSEventTypeOtherMouseUp;
    if (!press && !end) { [self under_send:e]; return; }
    say([NSString stringWithFormat:@"%@ #%ld key %d window %@: %@", press ? @"PRESS" : @"release", (long)e.eventNumber, e.window.isKeyWindow, NSStringFromClass(e.window.class), chain(e)]);
    current = press ? e : nil; layouts = 0; [self under_send:e]; current = nil;
    if (press) say([NSString stringWithFormat:@"  sent, layouts %d: %@", layouts, chain(e)]);
}
@end
static void swap(Class k, SEL a, SEL b) { method_exchangeImplementations(class_getInstanceMethod(k, a), class_getInstanceMethod(k, b)); }
__attribute__((constructor)) static void start(void) {
    if (![NSProcessInfo.processInfo.arguments.firstObject hasSuffix:[NSString stringWithUTF8String:getenv("UNDER_APP")]]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        swap(NSWindow.class, @selector(layoutIfNeeded), @selector(under_layout)); swap(NSApplication.class, @selector(sendEvent:), @selector(under_send:)); say(@"ready");
    });
}
