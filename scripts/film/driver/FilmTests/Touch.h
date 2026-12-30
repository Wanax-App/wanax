#import <UIKit/UIKit.h>

/// Touches sent straight to the simulator, without XCTest looking at the app around them. XCTest's own
/// taps and drags read the whole accessibility tree before, during and after the gesture, and every
/// reading freezes the app for a tenth of a second or more; in the film that showed as stutter.
@interface Touch : NSObject
/// One path per finger; a path is a list of `x, y, seconds` from the start. Returns when the gesture is over.
+ (BOOL)play:(NSArray<NSArray<NSArray<NSNumber *> *> *> *)fingers;
@end
