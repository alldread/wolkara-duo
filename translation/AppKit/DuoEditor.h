#import <UIKit/UIKit.h>
@class AKDuoLayout, AKDuoSlot;

// Change one spell button: the key it sends and the picture it shows.
@interface AKDuoSlotEditor : UIViewController
- (instancetype)initWithLayout:(AKDuoLayout *)layout slot:(AKDuoSlot *)slot icon:(UIImage *)icon changed:(void (^)(void))changed;
@end
