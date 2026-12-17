#import <UIKit/UIKit.h>

// One spell slot on the thumb arcs. Slots are positions (L0 to L6 on the left
// arc, R0 to R6 on the right), so a slot keeps its place when its key changes.
@interface AKDuoSlot : NSObject
@property(nonatomic,copy) NSString *slot;   // L0 ... R6
@property(nonatomic,copy) NSString *key;    // binding style: "1", "Q", "SHIFT-1", "CTRL-E", "F5"
@property(nonatomic,copy) NSString *art;    // "game" (icon of what the key casts) or "custom"
@property(nonatomic,copy) NSString *name;   // spell or item name when known
@property(nonatomic,copy) NSString *action; // "s853" spell or "i6948" item, from the addon
@end

@interface AKDuoLayout : NSObject
- (instancetype)initWithFolder:(NSString *)folder;
@property(nonatomic,readonly) NSArray<AKDuoSlot *> *left, *right;
- (AKDuoSlot *)slotForKey:(NSString *)key;
- (UIImage *)iconForSlot:(AKDuoSlot *)slot;
- (void)save;
- (void)resetSlot:(AKDuoSlot *)slot;
- (void)setCustomImage:(UIImage *)image forSlot:(AKDuoSlot *)slot;
// Fetches and caches the Wowhead icon for a spell or item ("s853", "i6948").
// completion runs on the main thread with nil on failure.
- (void)fetchIconForAction:(NSString *)action completion:(void (^)(UIImage *icon, NSString *name))completion;
// Accepts a Wowhead link, "spell=853", "s853" or a bare spell number.
+ (NSString *)actionFromWowheadText:(NSString *)text;
@end

// Short label for a binding: "SHIFT-1" -> "⇧1", "CTRL-Q" -> "⌃Q".
NSString *AKDuoKeyLabel(NSString *key);
BOOL AKDuoKeyHasModifier(NSString *key);
// Every key the editor offers, without modifiers.
NSArray<NSString *> *AKDuoBaseKeys(void);
