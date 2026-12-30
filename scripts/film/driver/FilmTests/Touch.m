#import "Touch.h"
#import <XCTest/XCTest.h>

// Parts of XCTest without public headers; WebDriverAgent drives iOS the same way.
@interface XCPointerEventPath : NSObject
- (instancetype)initForTouchAtPoint:(CGPoint)point offset:(double)offset;
- (void)moveToPoint:(CGPoint)point atOffset:(double)offset;
- (void)liftUpAtOffset:(double)offset;
@end
@interface XCSynthesizedEventRecord : NSObject
- (instancetype)initWithName:(NSString *)name interfaceOrientation:(UIInterfaceOrientation)orientation;
- (void)addPointerEventPath:(XCPointerEventPath *)path;
@end
@protocol FilmEventSynthesizing <NSObject>
- (void)synthesizeEvent:(XCSynthesizedEventRecord *)event completion:(void (^)(BOOL, NSError *))completion;
@end
@interface XCUIDevice (Film)
- (id<FilmEventSynthesizing>)eventSynthesizer;
@end

@implementation Touch
+ (BOOL)play:(NSArray<NSArray<NSArray<NSNumber *> *> *> *)fingers {
    XCSynthesizedEventRecord *record = [[NSClassFromString(@"XCSynthesizedEventRecord") alloc] initWithName:@"film" interfaceOrientation:UIInterfaceOrientationPortrait];
    for (NSArray<NSArray<NSNumber *> *> *points in fingers) {
        CGPoint first = CGPointMake(points[0][0].doubleValue, points[0][1].doubleValue);
        XCPointerEventPath *path = [[NSClassFromString(@"XCPointerEventPath") alloc] initForTouchAtPoint:first offset:points[0][2].doubleValue];
        for (NSUInteger i = 1; i < points.count; i++)
            [path moveToPoint:CGPointMake(points[i][0].doubleValue, points[i][1].doubleValue) atOffset:points[i][2].doubleValue];
        [path liftUpAtOffset:points.lastObject[2].doubleValue + 0.02];
        [record addPointerEventPath:path];
    }
    __block BOOL done = NO, good = NO;
    [[XCUIDevice.sharedDevice eventSynthesizer] synthesizeEvent:record completion:^(BOOL ok, NSError *error) {
        if (error) NSLog(@"touch: %@", error);
        good = ok; done = YES;
    }];
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:60];
    while (!done && limit.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    return done && good;
}
@end
