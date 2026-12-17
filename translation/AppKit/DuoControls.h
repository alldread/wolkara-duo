#import <UIKit/UIKit.h>

@protocol AKDuoInput <NSObject>
- (void)duoDirection:(NSString *)key down:(BOOL)down;
- (void)duoLook:(BOOL)active;
- (void)duoLookBy:(CGPoint)delta;
- (void)duoAction:(NSString *)action;
- (void)duoModeChanged:(BOOL)folded;
@end

// Only activated by the local controls pack. The game remains its own viewport.
@interface AKDuoSurface : UIView
- (instancetype)initWithHost:(UIView<AKDuoInput> *)host folder:(NSString *)folder;
- (void)layoutAroundFold:(CGRect)fold;
- (void)releaseInputs;
@end
