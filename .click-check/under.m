// Test only: says what lies under each press, before, during and after Crest's own handling.
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
static NSEvent *current; static BOOL busy; static int layouts;
static void say(NSString *s) { FILE *f = fopen(getenv("UNDER_LOG"), "a"); fprintf(f, "LOOK %s\n", s.UTF8String); fclose(f); }
static void hosts(NSView *v, NSPoint p, NSMutableString *s) {
    if ([NSStringFromClass(v.class) containsString:@"BrowserWebHostView"]) [s appendFormat:@"[host hidden %d visible %@ holds %d]", v.isHiddenOrHasHiddenAncestor, NSStringFromRect(v.visibleRect), NSPointInRect([v convertPoint:p fromView:nil], v.visibleRect)];
    for (NSView *c in v.subviews) hosts(c, p, s);
}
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
    CFTimeInterval began = CACurrentMediaTime();
    BOOL press = e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeRightMouseDown || e.type == NSEventTypeOtherMouseDown;
    BOOL end = e.type == NSEventTypeLeftMouseUp || e.type == NSEventTypeRightMouseUp || e.type == NSEventTypeOtherMouseUp;
    if (!press && !end) { [self under_send:e]; return; }
    say([NSString stringWithFormat:@"%@ clicks %ld at %.0f ms, sent %.0f ms ago, key %d first %@ window %@: %@", press ? @"PRESS" : @"release", (long)e.clickCount, fmod(CACurrentMediaTime(), 1000) * 1000, 1000 * (CACurrentMediaTime() - e.timestamp), e.window.isKeyWindow, NSStringFromClass(e.window.firstResponder.class), NSStringFromClass(e.window.class), chain(e)]);
    current = press ? e : nil; layouts = 0; [self under_send:e]; current = nil;
    if (press) say([NSString stringWithFormat:@"  sent, layouts %d: %@", layouts, chain(e)]);
    if (press && getenv("UNDER_LATER")) {
        NSMutableString *h = [NSMutableString string]; hosts(e.window.contentView, e.locationInWindow, h);
        say([NSString stringWithFormat:@"  took %.0f ms, %@", 1000 * (CACurrentMediaTime() - began), h]);
        for (NSNumber *ms in @[@0, @20, @50, @100, @200, @300, @500, @800]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ms.intValue * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ say([NSString stringWithFormat:@"  %@ ms later: %@", ms, chain(e)]); });
    }
}
@end
static void tell(NSString *name, SEL sel) {
    Class k = NSClassFromString(name); Method m = class_getInstanceMethod(k, sel);
    if (!m) { say([NSString stringWithFormat:@"no %@ %@", name, NSStringFromSelector(sel)]); return; }
    IMP old = method_getImplementation(m); BOOL returns = method_getTypeEncoding(m)[0] != 'v';
    IMP new = returns ? imp_implementationWithBlock(^BOOL(id me, id arg) { BOOL r = ((BOOL (*)(id, SEL, id))old)(me, sel, arg); say([NSString stringWithFormat:@"      %@ %@ says %d", name, NSStringFromSelector(sel), r]); return r; })
        : imp_implementationWithBlock(^(id me, id arg) { BOOL press = ![arg isKindOfClass:NSEvent.class] || ((NSEvent *)arg).type == NSEventTypeLeftMouseDown || ((NSEvent *)arg).type == NSEventTypeLeftMouseUp; if (press) say([NSString stringWithFormat:@"      %@ %@ type %ld on %p", name, NSStringFromSelector(sel), [arg isKindOfClass:NSEvent.class] ? (long)((NSEvent *)arg).type : -1L, me]); ((void (*)(id, SEL, id))old)(me, sel, arg); });
    if (!class_addMethod(k, sel, new, method_getTypeEncoding(m))) method_setImplementation(m, new);
}
static void away(NSView *v, NSMutableString *s) {
    Ivar a = class_getInstanceVariable(v.class, "isAway"); NSString *k = NSStringFromClass(v.class);
    if (a && ([k containsString:@"Backdrop"] || [k containsString:@"PaletteStage"] || [k containsString:@"HostedPiece"])) [s appendFormat:@"%@ away %d; ", [k containsString:@"Backdrop"] ? @"backdrop" : @"piece", *((unsigned char *)(__bridge void *)v + ivar_getOffset(a))];
    for (NSView *c in v.subviews) away(c, s);
}
static unsigned long word(id me, const char *n) { Ivar i = class_getInstanceVariable([me class], n); return i ? *(unsigned long *)((char *)(__bridge void *)me + ivar_getOffset(i)) : 1; }
static void bare(NSString *name, SEL sel) {
    Class k = NSClassFromString(name); Method m = class_getInstanceMethod(k, sel); IMP old = method_getImplementation(m);
    IMP new = imp_implementationWithBlock(^BOOL(id me) { BOOL r = ((BOOL (*)(id, SEL))old)(me, sel); say([NSString stringWithFormat:@"      page %@ says %d", NSStringFromSelector(sel), r]); return r; });
    if (!class_addMethod(k, sel, new, method_getTypeEncoding(m))) method_setImplementation(m, new);
}
static void why(void) {
    Method m = class_getInstanceMethod(NSClassFromString(@"CrestChromiumUI.BrowserMacWindow"), @selector(makeFirstResponder:)); IMP old = method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(^BOOL(NSWindow *me, NSResponder *arg) {
        NSMutableString *s = [NSMutableString string]; away(me.contentView, s); NSString *before = NSStringFromClass(me.firstResponder.class);
        unsigned long top = word(me, "topAddressEditor"), card = word(me, "commandPaletteCard"); BOOL takes = arg.acceptsFirstResponder;
        BOOL r = ((BOOL (*)(id, SEL, id))old)(me, @selector(makeFirstResponder:), arg);
        say([NSString stringWithFormat:@"      ASKED %@ takes %d from %@, top %lx card %lx, %@ says %d, now %@", NSStringFromClass(arg.class), takes, before, top, card, s, r, NSStringFromClass(me.firstResponder.class)]);
        if (!r) say([[NSThread callStackSymbols] componentsJoinedByString:@" | "]);
        return r; }));
}
static void swap(Class k, SEL a, SEL b) { method_exchangeImplementations(class_getInstanceMethod(k, a), class_getInstanceMethod(k, b)); }
__attribute__((constructor)) static void start(void) {
    if (![NSProcessInfo.processInfo.arguments.firstObject hasSuffix:[NSString stringWithUTF8String:getenv("UNDER_APP")]]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        swap(NSWindow.class, @selector(layoutIfNeeded), @selector(under_layout)); swap(NSApplication.class, @selector(sendEvent:), @selector(under_send:)); say(@"ready");
        NSString *r = @"RenderWidgetHostViewCocoa", *b = @"CrestChromiumUI.BrowserMacWindow";
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            tell(b, @selector(sendEvent:)); why(); bare(r, @selector(becomeFirstResponder)); bare(r, @selector(resignFirstResponder)); tell(r, @selector(mouseDown:)); tell(r, @selector(mouseUp:)); tell(r, NSSelectorFromString(@"mouseEvent:")); tell(r, NSSelectorFromString(@"shouldIgnoreMouseEvent:")); tell(r, @selector(acceptsFirstMouse:)); tell(@"NSView", @selector(mouseDown:)); say(@"told");
        });
    });
}
