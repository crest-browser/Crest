// Split View stress driver for a CI test copy of Crest (APP-1052 reproduction only; never shipped).
//
// Loaded with DYLD_INSERT_LIBRARIES into a copy signed without the hardened runtime. Nothing runs unless
// SPLIT_DRIVER_LOG names a log file. Once a browser window is up it runs randomized Split View steps on the main
// thread for SPLIT_DRIVER_SECONDS: main-menu split commands, tab selection, divider steps through the divider's own
// accessibility action, divider drags as window events, and window resizes. Each step is logged before it runs, so
// the log's last line names the step a crash interrupted.
#import <AppKit/AppKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static NSString *logPath;
static double runSeconds = 240;
static double startedAt;
static unsigned int seed = 1;
static unsigned long stepCount;
static unsigned long observedSplits;
static unsigned long performedSplits;
static __weak NSWindow *forcedKey;
static IMP originalKeyWindow;
static IMP originalIsKeyWindow;

static NSWindow *injectedKeyWindow(id self, SEL _cmd) {
    NSWindow *window = forcedKey;
    if (window && window.isVisible) return window;
    return ((NSWindow * (*)(id, SEL)) originalKeyWindow)(self, _cmd);
}

static BOOL injectedIsKeyWindow(id self, SEL _cmd) {
    NSWindow *window = forcedKey;
    if (window) return self == window;
    return ((BOOL(*)(id, SEL))originalIsKeyWindow)(self, _cmd);
}

static void logLine(NSString *line) {
    NSString *stamped = [NSString stringWithFormat:@"%8.2f %@\n", NSProcessInfo.processInfo.systemUptime - startedAt, line];
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:logPath];
    if (!handle) {
        [[NSFileManager defaultManager] createFileAtPath:logPath contents:nil attributes:nil];
        handle = [NSFileHandle fileHandleForWritingAtPath:logPath];
    }
    [handle seekToEndOfFile];
    [handle writeData:[stamped dataUsingEncoding:NSUTF8StringEncoding]];
    [handle synchronizeFile];
    [handle closeFile];
}

static unsigned int nextRandom(void) {
    seed = seed * 1103515245u + 12345u;
    return (seed >> 8) & 0xffffff;
}

static double uniform(double low, double high) { return low + (high - low) * (nextRandom() / (double)0xffffff); }

static NSWindow *browserWindow(void) {
    NSWindow *best = nil;
    CGFloat bestArea = 0;
    for (NSWindow *window in NSApp.windows) {
        if (!window.isVisible || [window isKindOfClass:NSPanel.class]) continue;
        if (!(window.styleMask & NSWindowStyleMaskTitled)) continue;
        CGFloat area = window.frame.size.width * window.frame.size.height;
        if (area > bestArea) { best = window; bestArea = area; }
    }
    return best;
}

static NSString *menu(NSString *title) {
    NSMutableArray<NSMenu *> *menus = [NSMutableArray arrayWithObject:NSApp.mainMenu];
    while (menus.count) {
        NSMenu *current = menus.firstObject;
        [menus removeObjectAtIndex:0];
        [current update];
        for (NSInteger i = 0; i < current.numberOfItems; i++) {
            NSMenuItem *item = [current itemAtIndex:i];
            if ([item.title isEqualToString:title]) {
                if (!item.isEnabled) return @"disabled";
                [current performActionForItemAtIndex:i];
                return @"performed";
            }
            if (item.submenu) [menus addObject:item.submenu];
        }
    }
    return @"not found";
}

static void collectElements(id element, NSString *label, NSMutableArray *found, int depth) {
    if (depth > 60 || !element) return;
    NSString *own = nil;
    if ([element respondsToSelector:@selector(accessibilityLabel)]) own = [element accessibilityLabel];
    if ([own isEqualToString:label]) {
        [found addObject:element];
        return;
    }
    NSArray *children = nil;
    if ([element respondsToSelector:@selector(accessibilityChildren)]) children = [element accessibilityChildren];
    for (id child in children) collectElements(child, label, found, depth + 1);
}

static NSArray *dividers(NSWindow *window) {
    NSMutableArray *found = [NSMutableArray array];
    collectElements(window, @"Resize Split View Columns", found, 0);
    return found;
}

static void postMouse(NSWindow *window, NSEventType type, NSPoint point) {
    NSEvent *event = [NSEvent mouseEventWithType:type location:point modifierFlags:0
                                       timestamp:NSProcessInfo.processInfo.systemUptime
                                    windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1
                                        pressure:type == NSEventTypeLeftMouseUp ? 0 : 1];
    if (getenv("SPLIT_DRIVER_SENDEVENT")) [window sendEvent:event];
    else [NSApp postEvent:event atStart:NO];
}

/// The gaps between the window's visible page views, left to right, as window points: where the dividers sit.
static NSArray<NSValue *> *pageGaps(NSWindow *window) {
    NSMutableArray<NSValue *> *pages = [NSMutableArray array];
    NSMutableArray<NSView *> *queue = [NSMutableArray arrayWithObject:window.contentView.superview ?: window.contentView];
    while (queue.count) {
        NSView *view = queue.firstObject;
        [queue removeObjectAtIndex:0];
        NSString *name = NSStringFromClass(view.class);
        if ([view isKindOfClass:NSClassFromString(@"WKWebView")] || [name isEqualToString:@"RenderWidgetHostViewCocoa"]) {
            if (!view.isHiddenOrHasHiddenAncestor && view.window && view.bounds.size.width > 50 && view.alphaValue > 0)
                [pages addObject:[NSValue valueWithRect:[view convertRect:view.bounds toView:nil]]];
            continue;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    [pages sortUsingComparator:^NSComparisonResult(NSValue *a, NSValue *b) {
        return [@(NSMinX(a.rectValue)) compare:@(NSMinX(b.rectValue))];
    }];
    NSMutableArray<NSValue *> *gaps = [NSMutableArray array];
    for (NSUInteger i = 1; i < pages.count; i++) {
        NSRect left = pages[i - 1].rectValue, right = pages[i].rectValue;
        if (NSMinX(right) < NSMaxX(left) - 2) continue;
        CGFloat top = MIN(NSMaxY(left), NSMaxY(right)), bottom = MAX(NSMinY(left), NSMinY(right));
        if (top - bottom < 100) continue;
        [gaps addObject:[NSValue valueWithPoint:NSMakePoint((NSMaxX(left) + NSMinX(right)) / 2, (top + bottom) / 2)]];
    }
    return gaps;
}

static NSString *dragDividerBy(NSWindow *window, double low, double high, int minFrames, int extraFrames);

static NSString *stepDivider(NSWindow *window) {
    NSArray *handles = dividers(window);
    // SwiftUI builds its accessibility tree only for an assistive client, so without one a step is a short drag.
    if (!handles.count) return dragDividerBy(window, -40, 40, 2, 3);
    id handle = handles[nextRandom() % handles.count];
    int steps = 1 + nextRandom() % 6;
    BOOL increment = nextRandom() % 2;
    for (int i = 0; i < steps; i++) {
        if (increment && [handle respondsToSelector:@selector(accessibilityPerformIncrement)])
            [handle accessibilityPerformIncrement];
        else if (!increment && [handle respondsToSelector:@selector(accessibilityPerformDecrement)])
            [handle accessibilityPerformDecrement];
    }
    return [NSString stringWithFormat:@"%@ x%d of %lu", increment ? @"increment" : @"decrement", steps,
                                      (unsigned long)handles.count];
}

static NSString *describeGaps(NSArray<NSValue *> *gaps) {
    NSMutableArray *xs = [NSMutableArray array];
    for (NSValue *gap in gaps) [xs addObject:[NSString stringWithFormat:@"%.0f", gap.pointValue.x]];
    return [xs componentsJoinedByString:@","];
}

static NSString *dragDividerBy(NSWindow *window, double low, double high, int minFrames, int extraFrames) {
    NSArray<NSValue *> *gaps = pageGaps(window);
    if (!gaps.count) return @"no gap";
    NSPoint start = gaps[nextRandom() % gaps.count].pointValue;
    double travel = uniform(low, high);
    int frames = minFrames + nextRandom() % extraFrames;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((frames + 8) * 16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        logLine([NSString stringWithFormat:@"  gaps after drag: %@", describeGaps(pageGaps(window))]);
    });
    postMouse(window, NSEventTypeLeftMouseDown, start);
    for (int i = 1; i <= frames; i++) {
        NSPoint point = NSMakePoint(start.x + travel * i / frames, start.y);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            postMouse(window, NSEventTypeLeftMouseDragged, point);
            if (i == frames) postMouse(window, NSEventTypeLeftMouseUp, point);
        });
    }
    return [NSString stringWithFormat:@"drag %.0f over %d frames from %.0f,%.0f (gaps %@)", travel, frames, start.x,
                                      start.y, describeGaps(gaps)];
}

static NSString *dragDivider(NSWindow *window) { return dragDividerBy(window, -220, 220, 8, 16); }

static void dumpAccessibility(id element, int depth, int *budget) {
    if (depth > 40 || *budget <= 0 || !element) return;
    (*budget)--;
    NSString *label = [element respondsToSelector:@selector(accessibilityLabel)] ? [element accessibilityLabel] : nil;
    NSString *role = [element respondsToSelector:@selector(accessibilityRole)] ? [element accessibilityRole] : nil;
    NSArray *children = [element respondsToSelector:@selector(accessibilityChildren)] ? [element accessibilityChildren] : nil;
    if (label.length || depth < 6)
        logLine([NSString stringWithFormat:@"ax %*s%@ %@ \"%@\" (%lu)", depth, "", NSStringFromClass([element class]), role,
                                          label, (unsigned long)children.count]);
    for (id child in children) dumpAccessibility(child, depth + 1, budget);
}

static NSString *resizeWindow(NSWindow *window, BOOL animated) {
    NSRect visible = window.screen.visibleFrame;
    if (NSIsEmptyRect(visible)) visible = NSMakeRect(0, 0, 1440, 900);
    CGFloat width = uniform(MAX(760, visible.size.width * 0.55), visible.size.width);
    CGFloat height = uniform(MAX(560, visible.size.height * 0.6), visible.size.height);
    NSRect target = NSMakeRect(visible.origin.x + uniform(0, visible.size.width - width),
                               visible.origin.y + uniform(0, visible.size.height - height), width, height);
    if (animated) {
        [window setFrame:target display:YES animate:YES];
        return [NSString stringWithFormat:@"animated to %.0fx%.0f", width, height];
    }
    // A live resize: many small frames, one per display refresh.
    NSRect from = window.frame;
    int frames = 10 + nextRandom() % 20;
    for (int i = 1; i <= frames; i++) {
        CGFloat t = (CGFloat)i / frames;
        NSRect frame = NSMakeRect(from.origin.x + (target.origin.x - from.origin.x) * t,
                                  from.origin.y + (target.origin.y - from.origin.y) * t,
                                  from.size.width + (target.size.width - from.size.width) * t,
                                  from.size.height + (target.size.height - from.size.height) * t);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 16 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            [window setFrame:frame display:YES];
        });
    }
    return [NSString stringWithFormat:@"live to %.0fx%.0f over %d frames", width, height, frames];
}

static NSString *split(void) {
    NSString *result = menu(@"Split With Next Tab");
    for (int tries = 0; [result isEqualToString:@"disabled"] && tries < 4; tries++) {
        menu([NSString stringWithFormat:@"Select Tab %u", 1 + nextRandom() % 9]);
        result = menu(@"Split With Next Tab");
    }
    return result;
}

typedef struct {
    const char *name;
    double weight;
} Operation;

static const Operation operations[] = {
    {"split", 16}, {"dragonly", 0}, {"remove", 6}, {"separate", 3}, {"left", 5}, {"right", 5}, {"focusnext", 7},
    {"focusprev", 5}, {"select", 8}, {"nexttab", 4}, {"prevtab", 3}, {"duplicate", 1.5}, {"divider", 10},
    {"drag", 8}, {"livewindow", 5}, {"animwindow", 3}, {"sidebar", 2}, {"space", 2}, {"axdump", 0.3},
};

static NSString *perform(const char *name, NSWindow *window) {
    NSString *op = @(name);
    if ([op isEqualToString:@"split"]) return split();
    if ([op isEqualToString:@"remove"]) return menu(@"Remove Tab From Split");
    if ([op isEqualToString:@"separate"]) return menu(@"Separate All Tabs");
    if ([op isEqualToString:@"left"]) return menu(@"Move Split Card Left");
    if ([op isEqualToString:@"right"]) return menu(@"Move Split Card Right");
    if ([op isEqualToString:@"focusnext"]) return menu(@"Focus Next Split Card");
    if ([op isEqualToString:@"focusprev"]) return menu(@"Focus Previous Split Card");
    if ([op isEqualToString:@"select"]) return menu([NSString stringWithFormat:@"Select Tab %u", 1 + nextRandom() % 9]);
    if ([op isEqualToString:@"nexttab"]) return menu(@"Next Tab");
    if ([op isEqualToString:@"prevtab"]) return menu(@"Previous Tab");
    if ([op isEqualToString:@"duplicate"]) return menu(@"Duplicate Tab");
    if ([op isEqualToString:@"divider"]) return stepDivider(window);
    if ([op isEqualToString:@"drag"]) return dragDivider(window);
    if ([op isEqualToString:@"livewindow"]) return resizeWindow(window, NO);
    if ([op isEqualToString:@"animwindow"]) return resizeWindow(window, YES);
    if ([op isEqualToString:@"sidebar"]) return menu(@"Toggle Sidebar");
    if ([op isEqualToString:@"axdump"]) {
        int budget = 400;
        dumpAccessibility(window, 0, &budget);
        return @"dumped";
    }
    if ([op isEqualToString:@"space"]) return menu(nextRandom() % 2 ? @"Next Space" : @"Previous Space");
    return @"unknown";
}

/// SPLIT_DRIVER_OPS, a comma-separated list, limits the run to those operations.
static double weight(const Operation *operation) {
    const char *only = getenv("SPLIT_DRIVER_OPS");
    if (!only) return operation->weight;
    NSArray *names = [@(only) componentsSeparatedByString:@","];
    return [names containsObject:@(operation->name)] ? MAX(operation->weight, 1) : 0;
}

static void step(void) {
    if (NSProcessInfo.processInfo.systemUptime - startedAt > runSeconds) {
        logLine([NSString stringWithFormat:@"FINISHED %lu steps, %lu split commands, %lu steps with multiple pages",
                                          stepCount, performedSplits, observedSplits]);
        return;
    }
    NSWindow *window = browserWindow();
    if (!window) {
        logLine(@"no browser window");
    } else {
        forcedKey = window;
        double total = 0;
        size_t count = sizeof(operations) / sizeof(operations[0]);
        for (size_t i = 0; i < count; i++) total += weight(&operations[i]);
        double pick = uniform(0, total);
        const Operation *chosen = &operations[0];
        for (size_t i = 0; i < count; i++) {
            if (weight(&operations[i]) <= 0) continue;
            chosen = &operations[i];
            if (pick < weight(&operations[i])) break;
            pick -= weight(&operations[i]);
        }
        stepCount++;
        logLine([NSString stringWithFormat:@"step %lu %s", stepCount, chosen->name]);
        if (pageGaps(window).count) observedSplits++;
        NSString *result = perform(chosen->name, window);
        if (strcmp(chosen->name, "split") == 0 && [result isEqualToString:@"performed"]) performedSplits++;
        logLine([NSString stringWithFormat:@"  -> %@", result]);
    }
    double pause = uniform(0.05, 0.6);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(pause * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        step();
    });
}

static void waitForWindow(int attempt) {
    NSWindow *window = browserWindow();
    if (window && attempt > 6) {
        forcedKey = window;
        if (!getenv("SPLIT_DRIVER_BACKGROUND")) {
            [NSApp activateIgnoringOtherApps:YES];
            [window makeKeyAndOrderFront:nil];
        }
        logLine([NSString stringWithFormat:@"window %@ %.0fx%.0f; running %.0f s, seed %u", window.title,
                                          window.frame.size.width, window.frame.size.height, runSeconds, seed]);
        if (getenv("SPLIT_DRIVER_SEED_ONLY")) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                logLine(@"SEED COMPLETE");
                [NSApp terminate:nil];
            });
            return;
        }
        int budget = 400;
        dumpAccessibility(window, 0, &budget);
        NSString *result = split();
        logLine([NSString stringWithFormat:@"initial split -> %@", result]);
        if ([result isEqualToString:@"performed"]) performedSplits++;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            step();
        });
        return;
    }
    if (attempt > 240) {
        logLine(@"no browser window after 120 s");
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        waitForWindow(attempt + 1);
    });
}

__attribute__((constructor)) static void start(void) {
    NSDictionary *environment = NSProcessInfo.processInfo.environment;
    logPath = environment[@"SPLIT_DRIVER_LOG"];
    if (!logPath.length) return;
    // Children the app starts (helpers, renderers) must not run the driver too.
    unsetenv("DYLD_INSERT_LIBRARIES");
    unsetenv("SPLIT_DRIVER_LOG");
    if (environment[@"SPLIT_DRIVER_SECONDS"]) runSeconds = [environment[@"SPLIT_DRIVER_SECONDS"] doubleValue];
    if (environment[@"SPLIT_DRIVER_SEED"]) seed = (unsigned int)[environment[@"SPLIT_DRIVER_SEED"] intValue];
    startedAt = NSProcessInfo.processInfo.systemUptime;
    Method keyWindow = class_getInstanceMethod(NSApplication.class, @selector(keyWindow));
    originalKeyWindow = method_setImplementation(keyWindow, (IMP)injectedKeyWindow);
    Method isKey = class_getInstanceMethod(NSWindow.class, @selector(isKeyWindow));
    originalIsKeyWindow = method_setImplementation(isKey, (IMP)injectedIsKeyWindow);
    logLine([NSString stringWithFormat:@"loaded into %@ pid %d", NSBundle.mainBundle.bundleIdentifier, getpid()]);
    dispatch_async(dispatch_get_main_queue(), ^{ waitForWindow(0); });
}
