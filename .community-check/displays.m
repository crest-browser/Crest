// displays: adds one virtual display to the left of the main one and one to its right, until it is stopped.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic) unsigned hiDPI; @property(nonatomic, retain) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property(nonatomic, retain) dispatch_queue_t queue; @property(nonatomic, retain) NSString *name;
@property(nonatomic) unsigned maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum; @property(nonatomic) CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(id)d; - (BOOL)applySettings:(id)s; @property(readonly, nonatomic) unsigned displayID;
@end
int main(void) { @autoreleasepool {
  NSMutableArray *kept = [NSMutableArray array];
  for (int i = 0; i < 2; i++) {
    CGVirtualDisplayDescriptor *d = [CGVirtualDisplayDescriptor new];
    d.queue = dispatch_get_main_queue(); d.name = i ? @"Right" : @"Left"; d.maxPixelsWide = 1600; d.maxPixelsHigh = 1000;
    d.sizeInMillimeters = CGSizeMake(500, 312); d.productID = 0x1234 + i; d.vendorID = 0x3456; d.serialNum = 1 + i;
    CGVirtualDisplay *v = [[CGVirtualDisplay alloc] initWithDescriptor:d];
    CGVirtualDisplaySettings *s = [CGVirtualDisplaySettings new];
    s.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:1600 height:1000 refreshRate:60]];
    printf("display %u %s\n", v.displayID, [v applySettings:s] ? "on" : "FAILED"); if (v) [kept addObject:v];
  }
  sleep(2); CGRect main = CGDisplayBounds(CGMainDisplayID()); CGDisplayConfigRef c; CGBeginDisplayConfiguration(&c);
  if (kept.count == 2) { CGConfigureDisplayOrigin(c, [kept[0] displayID], -1600, 0); CGConfigureDisplayOrigin(c, [kept[1] displayID], main.size.width, 0); }
  printf("placed %d\n", CGCompleteDisplayConfiguration(c, kCGConfigureForSession)); sleep(1);
  CGDirectDisplayID ids[8]; uint32_t n = 0; CGGetActiveDisplayList(8, ids, &n);
  for (uint32_t i = 0; i < n; i++) { CGRect b = CGDisplayBounds(ids[i]); printf("bounds %u: %.0f %.0f %.0f %.0f\n", ids[i], b.origin.x, b.origin.y, b.size.width, b.size.height); }
  fflush(stdout); dispatch_main();
} }
