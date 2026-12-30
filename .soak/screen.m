// screen <points wide> <points high> <pid>: a large high-resolution screen for this Mac, which it makes the main one, then the app's window at full size.
#import <AppKit/AppKit.h>
@interface CGVirtualDisplayDescriptor : NSObject
@property (retain) dispatch_queue_t queue; @property (retain) NSString *name; @property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum; @property CGSize sizeInMillimeters; @property (copy) void (^terminationHandler)(id, id);
@end
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)w height:(unsigned int)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property (retain) NSArray *modes; @property unsigned int hiDPI;
@end
@interface CGVirtualDisplay : NSObject
@property (readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d; - (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@end
int main(int c, char **v) { @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0); unsigned w = atoi(v[1]), h = atoi(v[2]);
    CGVirtualDisplayDescriptor *d = [CGVirtualDisplayDescriptor new]; d.queue = dispatch_get_main_queue(); d.name = @"Large"; d.maxPixelsWide = w * 2; d.maxPixelsHigh = h * 2; d.sizeInMillimeters = CGSizeMake(700, 400); d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = 1;
    CGVirtualDisplay *s = [[CGVirtualDisplay alloc] initWithDescriptor:d]; CGVirtualDisplaySettings *t = [CGVirtualDisplaySettings new]; t.hiDPI = 1; t.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:w height:h refreshRate:60]];
    printf("applied %d id %u\n", [s applySettings:t], s.displayID); [NSThread sleepForTimeInterval:3];
    CGDisplayConfigRef k; CGBeginDisplayConfiguration(&k); CGDirectDisplayID was = CGMainDisplayID(); CGConfigureDisplayOrigin(k, s.displayID, 0, 0); CGConfigureDisplayOrigin(k, was, w, 0); int e = CGCompleteDisplayConfiguration(k, kCGConfigureForSession);
    CGDisplayModeRef m = CGDisplayCopyDisplayMode(CGMainDisplayID()); printf("SCREEN error %d main %zu x %zu points, %zu x %zu pixels\n", e, CGDisplayModeGetWidth(m), CGDisplayModeGetHeight(m), CGDisplayModeGetPixelWidth(m), CGDisplayModeGetPixelHeight(m));
    dispatch_main();
} }
