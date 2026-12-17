#import <UIKit/UIKit.h>

@interface AKDuoCompanion : UIView
- (instancetype)initWithFolder:(NSString *)folder;
@property(nonatomic,copy) void (^choose)(NSInteger mode);
@property(nonatomic,copy) void (^press)(NSString *key);
@property(nonatomic,copy) void (^expand)(void);
- (void)showMode:(NSInteger)mode cover:(BOOL)cover expanded:(BOOL)expanded;
@end
