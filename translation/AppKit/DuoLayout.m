#import "DuoLayout.h"

static NSArray<NSString *> *DefaultKeys(BOOL left) {
    return left?@[@"F",@"R",@"SHIFT-5",@"SHIFT-4",@"SHIFT-3",@"SHIFT-2",@"SHIFT-1"]:
                @[@"E",@"Q",@"5",@"4",@"3",@"2",@"1"];
}

NSString *AKDuoKeyLabel(NSString *key) {
    NSString *label=key;
    for (NSArray *pair in @[@[@"SHIFT-",@"⇧"],@[@"CTRL-",@"⌃"],@[@"ALT-",@"⌥"]])
        label=[label stringByReplacingOccurrencesOfString:pair[0] withString:pair[1]];
    return label;
}
BOOL AKDuoKeyHasModifier(NSString *key) { return [key containsString:@"-"] && key.length>2; }
NSArray<NSString *> *AKDuoBaseKeys(void) {
    return @[@"1",@"2",@"3",@"4",@"5",@"6",@"7",@"8",@"9",@"0",@"-",@"=",
             @"Q",@"E",@"R",@"T",@"Y",@"F",@"G",@"H",@"Z",@"X",@"C",@"V",
             @"F1",@"F2",@"F3",@"F4",@"F5",@"F12"];
}

@implementation AKDuoSlot
@end

@implementation AKDuoLayout {
    NSString *_folder;
    NSMutableDictionary<NSString *,NSDictionary *> *_icons; // action -> {icon, name}
}
- (NSString *)path { return [_folder stringByAppendingPathComponent:@"layout.json"]; }
- (instancetype)initWithFolder:(NSString *)folder {
    if ((self=[super init])) {
        _folder=[folder copy];
        NSDictionary *saved=nil;
        NSData *data=[NSData dataWithContentsOfFile:self.path];
        if (data) saved=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![saved isKindOfClass:NSDictionary.class]) saved=@{};
        NSDictionary *slots=[saved[@"slots"] isKindOfClass:NSDictionary.class]?saved[@"slots"]:@{};
        _icons=[[saved[@"icons"] isKindOfClass:NSDictionary.class]?saved[@"icons"]:@{} mutableCopy];
        NSMutableArray *left=[NSMutableArray new], *right=[NSMutableArray new];
        for (int side=0;side<2;side++) {
            NSArray *keys=DefaultKeys(side==0);
            for (NSUInteger i=0;i<keys.count;i++) {
                AKDuoSlot *slot=[AKDuoSlot new];
                slot.slot=[NSString stringWithFormat:@"%@%lu",side==0?@"L":@"R",(unsigned long)i];
                NSDictionary *s=[slots[slot.slot] isKindOfClass:NSDictionary.class]?slots[slot.slot]:@{};
                slot.key=[s[@"key"] isKindOfClass:NSString.class]?s[@"key"]:keys[i];
                slot.art=[s[@"art"] isEqual:@"custom"]?@"custom":@"game";
                slot.name=[s[@"name"] isKindOfClass:NSString.class]?s[@"name"]:nil;
                slot.action=[s[@"action"] isKindOfClass:NSString.class]?s[@"action"]:nil;
                [(side==0?left:right) addObject:slot];
            }
        }
        _left=left; _right=right;
    }
    return self;
}
- (AKDuoSlot *)slotForKey:(NSString *)key {
    for (AKDuoSlot *slot in [_left arrayByAddingObjectsFromArray:_right]) if ([slot.key isEqual:key]) return slot;
    return nil;
}
- (void)save {
    NSMutableDictionary *slots=[NSMutableDictionary new];
    for (AKDuoSlot *slot in [_left arrayByAddingObjectsFromArray:_right]) {
        NSMutableDictionary *s=[@{@"key":slot.key,@"art":slot.art} mutableCopy];
        if (slot.name) s[@"name"]=slot.name;
        if (slot.action) s[@"action"]=slot.action;
        slots[slot.slot]=s;
    }
    NSData *data=[NSJSONSerialization dataWithJSONObject:@{@"version":@1,@"slots":slots,@"icons":_icons}
                                                 options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil];
    [data writeToFile:self.path atomically:YES];
}
- (NSString *)customPath:(AKDuoSlot *)slot {
    return [_folder stringByAppendingPathComponent:[NSString stringWithFormat:@"slot-%@.png",slot.slot]];
}
- (NSString *)cachePath:(NSString *)icon {
    return [[_folder stringByAppendingPathComponent:@"wowhead"] stringByAppendingPathComponent:[icon stringByAppendingString:@".jpg"]];
}
- (UIImage *)iconForSlot:(AKDuoSlot *)slot {
    if ([slot.art isEqual:@"custom"]) {
        UIImage *image=[UIImage imageWithContentsOfFile:[self customPath:slot]];
        if (image) return image;
    }
    NSString *icon=slot.action?_icons[slot.action][@"icon"]:nil;
    UIImage *cached=icon?[UIImage imageWithContentsOfFile:[self cachePath:icon]]:nil;
    if (cached) return cached;
    // Icons installed by hand, named after the original key ("1.jpg", "S1.jpg").
    NSString *legacy=[[slot.key stringByReplacingOccurrencesOfString:@"SHIFT-" withString:@"S"] stringByAppendingString:@".jpg"];
    return [UIImage imageWithContentsOfFile:[_folder stringByAppendingPathComponent:legacy]];
}
- (void)resetSlot:(AKDuoSlot *)slot {
    NSUInteger index=[[slot.slot substringFromIndex:1] integerValue];
    slot.key=DefaultKeys([slot.slot hasPrefix:@"L"])[index];
    slot.art=@"game";
    [NSFileManager.defaultManager removeItemAtPath:[self customPath:slot] error:nil];
    [self save];
}
- (void)setCustomImage:(UIImage *)image forSlot:(AKDuoSlot *)slot {
    // Square crop from the centre, stored small: the button is under 80 points.
    CGFloat side=MIN(image.size.width,image.size.height);
    CGRect crop=CGRectMake((image.size.width-side)/2,(image.size.height-side)/2,side,side);
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(192,192)];
    UIImage *square=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGFloat scale=192/side;
        [image drawInRect:CGRectMake(-crop.origin.x*scale,-crop.origin.y*scale,image.size.width*scale,image.size.height*scale)];
    }];
    [UIImagePNGRepresentation(square) writeToFile:[self customPath:slot] atomically:YES];
    slot.art=@"custom";
    [self save];
}
+ (NSString *)actionFromWowheadText:(NSString *)text {
    NSString *t=[text.lowercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSRegularExpression *link=[NSRegularExpression regularExpressionWithPattern:@"(spell|item)[=/](\\d+)" options:0 error:nil];
    NSTextCheckingResult *m=[link firstMatchInString:t options:0 range:NSMakeRange(0,t.length)];
    if (m) return [NSString stringWithFormat:@"%@%@",[[t substringWithRange:[m rangeAtIndex:1]] substringToIndex:1],[t substringWithRange:[m rangeAtIndex:2]]];
    NSRegularExpression *bare=[NSRegularExpression regularExpressionWithPattern:@"^([si]?)(\\d+)$" options:0 error:nil];
    m=[bare firstMatchInString:t options:0 range:NSMakeRange(0,t.length)];
    if (!m) return nil;
    NSString *kind=[t substringWithRange:[m rangeAtIndex:1]];
    return [NSString stringWithFormat:@"%@%@",kind.length?kind:@"s",[t substringWithRange:[m rangeAtIndex:2]]];
}
- (void)fetchIconForAction:(NSString *)action completion:(void (^)(UIImage *, NSString *))completion {
    void (^finish)(UIImage *,NSString *)=^(UIImage *image,NSString *name) {
        dispatch_async(dispatch_get_main_queue(),^{ completion(image,name); });
    };
    if (action.length<2) { finish(nil,nil); return; }
    NSDictionary *known=_icons[action];
    UIImage *cached=known?[UIImage imageWithContentsOfFile:[self cachePath:known[@"icon"]]]:nil;
    if (cached) { finish(cached,known[@"name"]); return; }
    [self fetch:action space:0 finish:finish];
}
- (void)fetch:(NSString *)action space:(NSUInteger)space finish:(void (^)(UIImage *,NSString *))finish {
    // WoW Forever shares Classic's spells; Wowhead's Classic data has their icons.
    NSArray *namespaces=@[@"classic/",@""];
    if (space>=namespaces.count) { finish(nil,nil); return; }
    NSString *kind=[action hasPrefix:@"i"]?@"item":@"spell", *number=[action substringFromIndex:1];
    NSURL *url=[NSURL URLWithString:[NSString stringWithFormat:@"https://nether.wowhead.com/%@tooltip/%@/%@",namespaces[space],kind,number]];
    [[NSURLSession.sharedSession dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        NSDictionary *json=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        NSString *icon=[json isKindOfClass:NSDictionary.class]?json[@"icon"]:nil;
        NSString *name=[json isKindOfClass:NSDictionary.class]?json[@"name"]:nil;
        NSCharacterSet *bad=[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789_-"] invertedSet];
        if (![icon isKindOfClass:NSString.class] || !icon.length || [icon.lowercaseString rangeOfCharacterFromSet:bad].location!=NSNotFound) {
            [self fetch:action space:space+1 finish:finish];
            return;
        }
        icon=icon.lowercaseString;
        NSURL *art=[NSURL URLWithString:[NSString stringWithFormat:@"https://wow.zamimg.com/images/wow/icons/large/%@.jpg",icon]];
        [[NSURLSession.sharedSession dataTaskWithURL:art completionHandler:^(NSData *jpg, NSURLResponse *r2, NSError *e2) {
            UIImage *image=jpg?[UIImage imageWithData:jpg]:nil;
            if (!image) { finish(nil,nil); return; }
            NSString *path=[self cachePath:icon];
            [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
            [jpg writeToFile:path atomically:YES];
            NSString *clean=[name isKindOfClass:NSString.class]?name:@"";
            dispatch_async(dispatch_get_main_queue(),^{
                self->_icons[action]=@{@"icon":icon,@"name":clean};
                [self save];
            });
            finish(image,clean.length?clean:nil);
        }] resume];
    }] resume];
}
@end
