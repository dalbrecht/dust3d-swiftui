// Plays a script of pointer moves, clicks, drags and wheel turns inside Mote3D, through its normal event queue.
// Loaded into a local build with DYLD_INSERT_LIBRARIES. Set MOTE3D_CLIP to the script's path; each new version is played.
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static NSWindow *window; static CALayer *pointer; static NSPoint at; static BOOL pressed; static NSEventModifierFlags mods;
static NSString *logPath; static NSInteger number;

static void note(NSString *s) {
    NSString *line = [NSString stringWithFormat:@"%.3f %@\n", NSDate.date.timeIntervalSince1970, s];
    NSFileHandle *f = [NSFileHandle fileHandleForWritingAtPath:logPath];
    if (!f) { [line writeToFile:logPath atomically:NO encoding:NSUTF8StringEncoding error:nil]; return; }
    [f seekToEndOfFile]; [f writeData:[line dataUsingEncoding:NSUTF8StringEncoding]]; [f closeFile];
}
static NSWindow *find(NSString *title) {
    for (NSWindow *w in NSApp.windows) if (w.isVisible && w.frame.size.width > 700 && (!title.length || [w.title isEqual:title])) return w;
    return nil;
}
static NSPoint base(NSPoint p) { return NSMakePoint(p.x, window.frame.size.height - p.y); }
static void showPointer(void) {
    NSView *root = window.contentView.superview; root.wantsLayer = YES;
    if (!pointer) {
        NSCursor *c = NSCursor.arrowCursor; pointer = CALayer.layer; pointer.zPosition = 1e6;
        NSSize s = c.image.size; pointer.bounds = CGRectMake(0, 0, s.width * 1.5, s.height * 1.5); pointer.contentsScale = 2;
        NSRect r = NSMakeRect(0, 0, s.width * 1.5, s.height * 1.5);
        NSImage *big = [NSImage imageWithSize:r.size flipped:NO drawingHandler:^BOOL(NSRect d) { [c.image drawInRect:d]; return YES; }];
        pointer.contents = [big layerContentsForContentsScale:2];
        pointer.anchorPoint = CGPointMake(c.hotSpot.x / s.width, 1 - c.hotSpot.y / s.height);
    }
    if (pointer.superlayer != root.layer) [root.layer addSublayer:pointer];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    NSPoint p = base(at); if (root.layer.geometryFlipped || root.isFlipped) p = at;
    pointer.position = p; [CATransaction commit];
}
static void sendMouse(NSEventType type) {
    NSEvent *e = [NSEvent mouseEventWithType:type location:base(at) modifierFlags:mods timestamp:NSProcessInfo.processInfo.systemUptime
        windowNumber:window.windowNumber context:nil eventNumber:number clickCount:1 pressure:type == NSEventTypeLeftMouseUp ? 0 : 1];
    if (type == NSEventTypeMouseMoved) { [[window.contentView.superview hitTest:base(at)] mouseMoved:e]; return; }
    [NSApp postEvent:e atStart:NO];
}
static void wheel(double amount, CGScrollEventUnit unit) {
    CGEventRef c = CGEventCreateScrollWheelEvent(NULL, unit, 1, (int)amount);
    CGEventSetFlags(c, (CGEventFlags)mods);
    NSPoint s = [window convertPointToScreen:base(at)];
    CGEventSetLocation(c, CGPointMake(s.x, NSScreen.screens.firstObject.frame.size.height - s.y));
    CGEventSetIntegerValueField(c, 51, window.windowNumber);
    NSEvent *e = [NSEvent eventWithCGEvent:c]; CFRelease(c);
    [[window.contentView.superview hitTest:base(at)] scrollWheel:e];
}
static void sleepFor(double s) { [NSThread sleepForTimeInterval:s]; }
#define ON_MAIN(...) dispatch_sync(dispatch_get_main_queue(), ^{ __VA_ARGS__; })
static void glide(NSPoint to, double seconds) {
    NSPoint from = at; NSTimeInterval began = NSProcessInfo.processInfo.systemUptime; double t = 0;
    while (t < 1) {  // Goes by the clock, so a busy app drops steps instead of slowing the pointer.
        sleepFor(1.0 / 60);
        t = MIN(1, (NSProcessInfo.processInfo.systemUptime - began) / MAX(seconds, 0.001));
        double e = t * t * (3 - 2 * t);
        ON_MAIN(at = NSMakePoint(from.x + (to.x - from.x) * e, from.y + (to.y - from.y) * e); showPointer();
             sendMouse(pressed ? NSEventTypeLeftMouseDragged : NSEventTypeMouseMoved));
    }
}
// Finds a control by the name VoiceOver reads, so scripts keep working when the layout changes.
static NSString *nameOf(id e) {
    for (NSString *k in @[@"accessibilityLabel", @"accessibilityTitle", @"accessibilityIdentifier"]) {
        if (![e respondsToSelector:NSSelectorFromString(k)]) continue;
        id v = [e valueForKey:k]; if ([v isKindOfClass:NSString.class] && [v length]) return v;
    }
    return @"";
}
static void walk(id e, int depth, void (^visit)(id, NSString *, NSRect)) {
    if (depth > 40) return;
    NSRect r = [e respondsToSelector:@selector(accessibilityFrame)] ? [e accessibilityFrame] : NSZeroRect;
    NSRect f = [window frame]; r.origin.x -= f.origin.x; r.origin.y = NSMaxY(f) - NSMaxY(r);
    visit(e, nameOf(e), r);
    NSArray *children = [e respondsToSelector:@selector(accessibilityChildren)] ? [e accessibilityChildren] : nil;
    if (!children.count && [e respondsToSelector:@selector(accessibilityAttributeValue:)])
        children = [e accessibilityAttributeValue:NSAccessibilityChildrenAttribute];
    if (!children.count && [e isKindOfClass:NSView.class]) children = [e subviews];
    for (id c in children) walk(c, depth + 1, visit);
}
static BOOL busy(void) {
    __block BOOL found = NO;
    walk(window.contentView.superview, 0, ^(id e, NSString *n, NSRect r) {
        id v = [e respondsToSelector:@selector(accessibilityValue)] ? [e accessibilityValue] : nil;
        for (NSString *s in @[n, [v isKindOfClass:NSString.class] ? v : @""])
            if ([s hasPrefix:@"Applying edit"] || [s hasPrefix:@"Updating"] || [s hasPrefix:@"Generating"]) found = YES;
    });
    return found;
}
static NSRect locate(NSString *name) {
    __block NSRect found = NSZeroRect;
    walk(window.contentView.superview, 0, ^(id e, NSString *n, NSRect r) { 
        if ([n isEqual:name] && r.size.width > 0 && (NSIsEmptyRect(found) || r.size.width * r.size.height < found.size.width * found.size.height)) found = r; });
    if (NSIsEmptyRect(found)) note([NSString stringWithFormat:@"! not found: %@", name]);
    return found;
}
// Where the document sits on the canvas, learned from one dot whose place and size are known.
// Characters use the axes of characters.py: across from the middle, and up from the ground.
static NSPoint mapScreen, mapModel; static double mapScale;
static BOOL menu(NSArray<NSString *> *path) {
    NSMenu *m = NSApp.mainMenu; NSMenuItem *item = nil;
    for (NSString *t in path) {
        [m update]; if ([m.delegate respondsToSelector:@selector(menuNeedsUpdate:)]) [m.delegate menuNeedsUpdate:m];
        item = nil; for (NSMenuItem *i in m.itemArray) if ([i.title hasPrefix:t]) { item = i; break; }
        if (!item) return NO; m = item.submenu;
    }
    if (!item.isEnabled) return NO;
    [item.menu performActionForItemAtIndex:[item.menu indexOfItem:item]]; return YES;
}
static BOOL yes(id self, SEL _cmd) { return YES; }
static BOOL acceptFirst(id self, SEL _cmd, NSEvent *event) { return YES; }
static void nothing(id self, SEL _cmd) {}
static void nothingWith(id self, SEL _cmd, id sender) {}
static void nothingWithFlag(id self, SEL _cmd, BOOL flag) {}
static void replace(Class c, SEL s, IMP with) {
    Method m = class_getInstanceMethod(c, s);
    if (m) class_replaceMethod(c, s, with, method_getTypeEncoding(m));
}
// Keeps the recorded window looking and acting active without taking the keyboard or the front from whoever is using the Mac.
static void holdActive(void) {
    static BOOL held; if (held) return; held = YES;
    for (Class c = object_getClass(window); c != NSResponder.class; c = class_getSuperclass(c)) {
        replace(c, @selector(isKeyWindow), (IMP)yes); replace(c, @selector(isMainWindow), (IMP)yes);
    }
    [window becomeMainWindow]; [window becomeKeyWindow];
    for (Class c = object_getClass(window); c != NSResponder.class; c = class_getSuperclass(c)) {
        for (NSString *s in @[@"makeKeyWindow", @"makeMainWindow", @"resignKeyWindow", @"resignMainWindow", @"becomeKeyWindow", @"becomeMainWindow"])
            replace(c, NSSelectorFromString(s), (IMP)nothing);
        replace(c, @selector(makeKeyAndOrderFront:), (IMP)nothingWith); replace(c, @selector(orderFront:), (IMP)nothingWith);
    }
    replace(object_getClass(NSApp), @selector(activateIgnoringOtherApps:), (IMP)nothingWithFlag);
    replace(object_getClass(NSApp), @selector(activate), (IMP)nothing);
    replace(object_getClass(NSApp), @selector(isActive), (IMP)yes);
}
static void play(NSString *text) {
    for (NSString *raw in [text componentsSeparatedByString:@"\n"]) {
        NSString *line = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (!line.length || [line hasPrefix:@"#"]) continue;
        NSArray<NSString *> *w = [line componentsSeparatedByString:@" "]; NSString *verb = w[0];
        double (^n)(NSUInteger, double) = ^(NSUInteger i, double d) { return i < w.count ? w[i].doubleValue : d; };
        NSString *rest = line.length > verb.length ? [line substringFromIndex:verb.length + 1] : @"";
        note(line);
        if ([verb isEqual:@"window"]) { ON_MAIN(window = find(rest); if (!window) note(@"! no window");
            // SwiftUI publishes its controls only when an accessibility client is present.
            [NSApp accessibilitySetValue:@YES forAttribute:@"AXEnhancedUserInterface"];
            if (window) holdActive()); }
        else if ([verb isEqual:@"size"]) { ON_MAIN(NSRect f = window.frame; f.size = NSMakeSize(n(1, 1300), n(2, 820)); [window setFrame:f display:YES]); }
        else if ([verb isEqual:@"at"]) { ON_MAIN(at = NSMakePoint(n(1, 0), n(2, 0)); showPointer()); }
        else if ([verb isEqual:@"move"]) glide(NSMakePoint(n(1, 0), n(2, 0)), n(3, 0.5));
        else if ([verb isEqual:@"down"]) { ON_MAIN(number++; pressed = YES; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.05); }
        else if ([verb isEqual:@"up"]) { ON_MAIN(pressed = NO; sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.05); }
        else if ([verb isEqual:@"click"]) {
            if (w.count > 2) glide(NSMakePoint(n(1, 0), n(2, 0)), n(3, 0.5));
            ON_MAIN(number++; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.08); ON_MAIN(sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.08);
        }
        else if ([verb isEqual:@"drag"]) { ON_MAIN(number++; pressed = YES; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.1);
            glide(NSMakePoint(n(1, 0), n(2, 0)), n(3, 0.8)); ON_MAIN(pressed = NO; sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.08); }
        // press <seconds> <name>: moves to a control and clicks it.
        else if ([verb isEqual:@"press"]) { __block NSRect r; NSString *name = [rest substringFromIndex:w[1].length + 1];
            ON_MAIN(r = locate(name)); if (NSIsEmptyRect(r)) continue;
            glide(NSMakePoint(NSMidX(r), NSMidY(r)), n(1, 0.5));
            ON_MAIN(number++; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.08); ON_MAIN(sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.08); }
        // map <across> <up> <radius> <name>: learns the canvas scale from a dot with this place and size.
        else if ([verb isEqual:@"map"]) { NSString *name = [[w subarrayWithRange:NSMakeRange(4, w.count - 4)] componentsJoinedByString:@" "];
            ON_MAIN(NSRect r = locate(name); mapScreen = NSMakePoint(NSMidX(r), NSMidY(r)); mapModel = NSMakePoint(n(1, 0), n(2, 0));
                 mapScale = r.size.width / (2 * n(3, 1)); note([NSString stringWithFormat:@"map %@ scale %.1f", NSStringFromRect(r), mapScale])); }
        // to <across> <up> [seconds]: moves to a place on the character. dot: moves there and clicks. pull: drags there.
        else if ([@[@"to", @"dot", @"pull"] containsObject:verb]) {
            if (mapScale <= 0) { note(@"! no map"); continue; }
            NSPoint p = NSMakePoint(mapScreen.x + (n(1, 0) - mapModel.x) * mapScale, mapScreen.y - (n(2, 0) - mapModel.y) * mapScale);
            BOOL pull = [verb isEqual:@"pull"];
            if (pull) { ON_MAIN(number++; pressed = YES; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.1); }
            glide(p, n(3, 0.5));
            if (pull) { ON_MAIN(pressed = NO; sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.08); }
            if ([verb isEqual:@"dot"]) { ON_MAIN(number++; sendMouse(NSEventTypeLeftMouseDown)); sleepFor(0.08); ON_MAIN(sendMouse(NSEventTypeLeftMouseUp)); sleepFor(0.08); } }
        // list: writes every named control to the log.
        else if ([verb isEqual:@"list"]) { ON_MAIN(walk(window.contentView.superview, 0, ^(id e, NSString *k, NSRect r) { if (k.length && r.size.width > 0) note([NSString stringWithFormat:@"  %@ %@", NSStringFromRect(r), k]); })); }
        else if ([verb isEqual:@"wheel"]) { int k = abs((int)n(1, 1)); double gap = n(2, 0.12);
            for (int i = 0; i < k; i++) { ON_MAIN(wheel(n(1, 1) > 0 ? 1 : -1, kCGScrollEventUnitLine)); sleepFor(gap); } }
        // scroll <points> [seconds]: scrolls a list or panel under the pointer. Positive goes down.
        else if ([verb isEqual:@"scroll"]) { double all = n(1, 100), done = 0, t = 0;
            NSTimeInterval began = NSProcessInfo.processInfo.systemUptime;
            while (t < 1) { sleepFor(1.0 / 60); t = MIN(1, (NSProcessInfo.processInfo.systemUptime - began) / n(2, 0.6));
                double to = round(all * t * t * (3 - 2 * t)), by = to - done;
                done = to; if (by != 0) ON_MAIN(wheel(-by, kCGScrollEventUnitPixel)); } }
        else if ([verb isEqual:@"hold"]) mods = [rest isEqual:@"shift"] ? NSEventModifierFlagShift : 0;
        // key <character>: presses one key, such as the canvas shortcuts. "escape" also works.
        else if ([verb isEqual:@"key"]) { ON_MAIN(NSString *k = [rest isEqual:@"escape"] ? @"\033" : rest;
            for (int i = 0; i < 2; i++) [NSApp postEvent:[NSEvent keyEventWithType:i ? NSEventTypeKeyUp : NSEventTypeKeyDown location:NSZeroPoint
                modifierFlags:mods timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:window.windowNumber context:nil
                characters:k charactersIgnoringModifiers:k isARepeat:NO keyCode:[rest isEqual:@"escape"] ? 53 : 0] atStart:NO]); sleepFor(0.1); }
        else if ([verb isEqual:@"wait"]) sleepFor(n(1, 1));
        else if ([verb isEqual:@"hide"]) { ON_MAIN([pointer removeFromSuperlayer]); }
        else if ([verb isEqual:@"menu"]) { ON_MAIN(if (!menu([rest componentsSeparatedByString:@" > "])) note(@"! menu item unavailable")); }
        // settle [seconds]: waits until the app has finished its edit and its preview, at most this long.
        else if ([verb isEqual:@"settle"]) { double most = n(1, 20); NSDate *from = NSDate.date; int calm = 0;
            while (calm < 2) {
                if (-from.timeIntervalSinceNow > most) { note(@"! the app was still busy"); break; }
                __block BOOL b; ON_MAIN(b = busy()); calm = b ? 0 : calm + 1; sleepFor(0.1);
            } }
        else if ([verb isEqual:@"say"]) continue;  // A caption. The log holds its time.
        else note([@"! unknown: " stringByAppendingString:verb]);
    }
    note(@"done");
}
__attribute__((constructor)) static void start(void) {
    const char *p = getenv("MOTE3D_CLIP"); if (!p) return;
    unsetenv("DYLD_INSERT_LIBRARIES");
    // The app stays in the background while it is recorded, so a click must count even when its window isn't active.
    class_replaceMethod(NSView.class, @selector(acceptsFirstMouse:), (IMP)acceptFirst, "B@:@");
    NSString *path = @(p); logPath = [path stringByAppendingString:@".log"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        NSDate *seen = nil;
        for (;;) { @autoreleasepool {
            NSDate *d = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileModificationDate;
            if (d && ![d isEqual:seen]) { seen = d; NSString *t = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil]; if (t.length) play(t); }
            sleepFor(0.1);
        } }
    });
}
