// Loaded into a test copy: drives Space switches from inside and makes every text field that gives up the
// keyboard wait on a nested run loop, as a slow input method makes AppKit do. Reports where that happened.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
static IMP origText, origWeb, origDeactivate; static BOOL spins; static int inUpdate, resigns; static volatile double beat;
static void say(NSString *s) { fprintf(stderr, "PROBE %s\n", s.UTF8String); fflush(stderr); }
static void note(NSString *who) {
    NSArray *stack = NSThread.callStackSymbols; BOOL update = NO; NSString *from = @"";
    for (NSString *l in stack) {
        if ([l containsString:@"Subgraph"] || [l containsString:@"UpdateStack"] || [l containsString:@"updateNSView"]) update = YES;
        if (!from.length) for (NSString *k in @[@"prepareHosts", @"CommandPaletteField", @"AddressFocusAction", @"setHidden", @"removeFromSuperview", @"FocusRestoration"])
            if ([l containsString:k]) { from = k; break; }
    }
    resigns++; if (update) inUpdate++;
    say([NSString stringWithFormat:@"  %@ gives up the keyboard, inside a SwiftUI update: %@, from: %@", who, update ? @"YES" : @"no", from]);
}
static void spin(void) { if (!spins) return; CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.25, false); }
static BOOL textResign(NSTextView *self, SEL _cmd) { note(NSStringFromClass(self.class)); BOOL r = ((BOOL(*)(id, SEL))origText)(self, _cmd); spin(); return r; }
static BOOL webResign(NSView *self, SEL _cmd) { note(@"web page"); return ((BOOL(*)(id, SEL))origWeb)(self, _cmd); }
static BOOL yes(id s, SEL c) { return YES; }
static NSWindow *window(void) { NSWindow *best = nil; for (NSWindow *w in NSApp.windows) if (w.isVisible && w.frame.size.height > 300 && w.frame.size.height > best.frame.size.height) best = w; return best; }
static NSTextField *field(NSView *v, BOOL settings) {
    if (v.isHidden) return nil;
    if ([v isKindOfClass:NSTextField.class]) { NSTextField *f = (id)v;
        if (settings ? [f.placeholderString ?: f.placeholderAttributedString.string isEqual:@"Search settings"] : [f.accessibilityIdentifier isEqual:@"start-page-command-palette-field"]) return f; }
    for (NSView *k in v.subviews) { NSTextField *f = field(k, settings); if (f) return f; } return nil; }
static NSView *web(NSView *v) { if (v.isHidden) return nil; if ([v isKindOfClass:NSClassFromString(@"WKWebView")]) return v; for (NSView *k in v.subviews) { NSView *f = web(k); if (f) return f; } return nil; }
static NSString *owner(void) { NSResponder *r = window().firstResponder; if ([r isKindOfClass:NSTextView.class] && ((NSTextView *)r).isFieldEditor) { NSTextField *f = (id)((NSTextView *)r).delegate; return [NSString stringWithFormat:@"text field \"%@\"", f.placeholderString ?: f.accessibilityIdentifier]; } return [NSStringFromClass(r.class) hasPrefix:@"WK"] || [r isKindOfClass:NSClassFromString(@"WKWebView")] ? @"web page" : NSStringFromClass(r.class); }
static void key(NSString *c, unsigned short code, NSEventModifierFlags m) {
    NSEvent *e = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:m timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window().windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:code];
    if (![NSApp.mainMenu performKeyEquivalent:e]) { say(@"  the menu didn't take the key"); [NSApp sendEvent:e]; } }
static void next(void) { say(@"switch"); key(@"\uF703", 124, NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagFunction); }
static void prev(void) { say(@"switch back"); key(@"\uF702", 123, NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagFunction); }
static void type(BOOL settings) { NSTextField *f = field(window().contentView, settings); if (!f) { say(@"  no field"); return; }
    [window() makeFirstResponder:f]; NSTextView *ed = (id)f.currentEditor; [ed insertText:@"a" replacementRange:ed.selectedRange]; [ed setMarkedText:@"ni" selectedRange:NSMakeRange(2, 0) replacementRange:NSMakeRange(NSNotFound, 0)];
    say([NSString stringWithFormat:@"  composing in %@ (%@)", owner(), ed.string]); }
static void after(double t, dispatch_block_t b) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * 1e9)), dispatch_get_main_queue(), b); }
static void end(NSString *name) { say([NSString stringWithFormat:@"RESULT %@ frozen=no resigned=%d insideUpdate=%d keyboard now: %@", name, resigns, inUpdate, owner()]); }
__attribute__((constructor)) static void load(void) {
    NSString *part = NSProcessInfo.processInfo.environment[@"PROBE"]; if (!part) return;
    unsetenv("DYLD_INSERT_LIBRARIES"); spins = [part containsString:@"spin"];
    if ([part containsString:@"reduce"]) method_setImplementation(class_getInstanceMethod(NSWorkspace.class, @selector(accessibilityDisplayShouldReduceMotion)), (IMP)yes);
    after(12, ^{
        Method m = class_getInstanceMethod(NSTextView.class, @selector(resignFirstResponder)); origText = method_setImplementation(m, (IMP)textResign);
        Class w = NSClassFromString(@"WKWebView"); if (w) { m = class_getInstanceMethod(w, @selector(resignFirstResponder)); origWeb = method_setImplementation(m, (IMP)webResign); }
        say([NSString stringWithFormat:@"window %@ key %d active %d, starts with %@", NSStringFromRect(window().frame), window().isKeyWindow, NSApp.isActive, owner()]);
        beat = CFAbsoluteTimeGetCurrent();
        [NSTimer scheduledTimerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *t) { beat = CFAbsoluteTimeGetCurrent(); }];
        [NSThread detachNewThreadWithBlock:^{ while (1) { usleep(500000); if (CFAbsoluteTimeGetCurrent() - beat > 7) { say([NSString stringWithFormat:@"RESULT %@ frozen=YES resigned=%d insideUpdate=%d", part, resigns, inUpdate]); return; } } }];
        if ([part containsString:@"start"]) { next();
            for (int i = 0; i < 4; i++) { after(3 + i * 5, ^{ type(NO); }); after(4 + i * 5, ^{ prev(); }); after(6 + i * 5, ^{ say([@"  then " stringByAppendingString:owner()]); next(); }); }
            after(24, ^{ prev(); }); after(27, ^{ end(part); });
        } else if ([part containsString:@"settings"]) { key(@",", 43, NSEventModifierFlagCommand);
            for (int i = 0; i < 4; i++) { after(3 + i * 5, ^{ type(YES); }); after(4 + i * 5, ^{ next(); }); after(6 + i * 5, ^{ say([@"  then " stringByAppendingString:owner()]); prev(); }); }
            after(24, ^{ end(part); });
        } else if ([part containsString:@"tabs"]) { next(); // from the Start Page to a tab of the same Space
            for (int i = 0; i < 4; i++) { after(3 + i * 5, ^{ type(NO); }); after(4 + i * 5, ^{ say(@"first tab"); key(@"1", 18, NSEventModifierFlagCommand); }); after(6 + i * 5, ^{ say([@"  then " stringByAppendingString:owner()]); prev(); }); after(7 + i * 5, ^{ next(); }); }
            after(24, ^{ end(part); });
        } else { // a page keeps the keyboard over a round trip
            for (int i = 0; i < 3; i++) { after(1 + i * 6, ^{ [window() makeFirstResponder:web(window().contentView)]; say([@"  page: " stringByAppendingString:owner()]); }); after(2 + i * 6, ^{ next(); }); after(4 + i * 6, ^{ say([@"  then " stringByAppendingString:owner()]); prev(); }); after(6 + i * 6, ^{ say([@"  back: " stringByAppendingString:owner()]); }); }
            after(20, ^{ end(part); });
        }
    });
}
