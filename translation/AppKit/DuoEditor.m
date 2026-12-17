#import "DuoEditor.h"
#import "DuoLayout.h"
#import <PhotosUI/PhotosUI.h>

static UIColor *EdInk(unsigned rgb) {
    return [UIColor colorWithRed:(rgb>>16)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

@interface AKDuoSlotEditor () <PHPickerViewControllerDelegate>
@end

@implementation AKDuoSlotEditor {
    AKDuoLayout *_layout;
    AKDuoSlot *_slot;
    UIImage *_icon;
    void (^_changed)(void);
    UIImageView *_preview;
    UILabel *_name, *_status;
    UISegmentedControl *_modifier;
    UIButton *_keyButton;
}
- (instancetype)initWithLayout:(AKDuoLayout *)layout slot:(AKDuoSlot *)slot icon:(UIImage *)icon changed:(void (^)(void))changed {
    if ((self=[super initWithNibName:nil bundle:nil])) {
        _layout=layout; _slot=slot; _icon=icon; _changed=[changed copy];
        self.title=@"Edit button";
    }
    return self;
}
- (NSString *)modifierPrefix {
    return @[@"",@"SHIFT-",@"CTRL-",@"ALT-"][MAX(0,_modifier.selectedSegmentIndex)];
}
- (NSString *)baseKey {
    NSString *key=_slot.key;
    for (NSString *m in @[@"SHIFT-",@"CTRL-",@"ALT-"]) if ([key hasPrefix:m]) return [key substringFromIndex:m.length];
    return key;
}
- (UILabel *)heading:(NSString *)text {
    UILabel *label=[UILabel new];
    label.text=text;
    label.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    label.textColor=EdInk(0x9fb0c4);
    return label;
}
- (UIButton *)action:(NSString *)title symbol:(NSString *)symbol selector:(SEL)selector {
    UIButtonConfiguration *config=[UIButtonConfiguration grayButtonConfiguration];
    config.title=title;
    config.image=[UIImage systemImageNamed:symbol];
    config.imagePadding=8;
    config.baseForegroundColor=EdInk(0xffdfa3);
    config.contentInsets=NSDirectionalEdgeInsetsMake(12,14,12,14);
    UIButton *button=[UIButton buttonWithConfiguration:config primaryAction:nil];
    button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;
    [button addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor=EdInk(0x0c1321);
    UILabel *title=[UILabel new];
    title.text=@"Edit button";
    title.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    title.textColor=UIColor.whiteColor;
    UIButtonConfiguration *doneConfig=[UIButtonConfiguration filledButtonConfiguration];
    doneConfig.title=@"Done"; doneConfig.baseBackgroundColor=EdInk(0xffdfa3); doneConfig.baseForegroundColor=EdInk(0x0b1a2a);
    doneConfig.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
    UIButton *done=[UIButton buttonWithConfiguration:doneConfig primaryAction:nil];
    done.accessibilityIdentifier=@"duo.editorDone";
    [done addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
    [done.widthAnchor constraintGreaterThanOrEqualToConstant:88].active=YES;
    UIView *spacer=[UIView new];
    UIStackView *bar=[[UIStackView alloc] initWithArrangedSubviews:@[title,spacer,done]];
    bar.alignment=UIStackViewAlignmentCenter;

    _preview=[[UIImageView alloc] initWithImage:_icon];
    _preview.backgroundColor=EdInk(0x1a2840);
    _preview.contentMode=UIViewContentModeScaleAspectFill;
    _preview.clipsToBounds=YES;
    _preview.layer.cornerRadius=36;
    _preview.layer.borderWidth=2;
    _preview.layer.borderColor=EdInk(0xc89954).CGColor;
    [_preview.widthAnchor constraintEqualToConstant:72].active=YES;
    [_preview.heightAnchor constraintEqualToConstant:72].active=YES;
    _name=[UILabel new];
    _name.font=[UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
    _name.textColor=UIColor.whiteColor;
    _name.numberOfLines=2;
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[_preview,_name]];
    top.spacing=16; top.alignment=UIStackViewAlignmentCenter;

    _modifier=[[UISegmentedControl alloc] initWithItems:@[@"No modifier",@"Shift",@"Ctrl",@"Alt"]];
    _modifier.selectedSegmentTintColor=EdInk(0xffdfa3);
    [_modifier setTitleTextAttributes:@{NSForegroundColorAttributeName:EdInk(0x0b1a2a)} forState:UIControlStateSelected];
    NSUInteger mod=[_slot.key hasPrefix:@"SHIFT-"]?1:[_slot.key hasPrefix:@"CTRL-"]?2:[_slot.key hasPrefix:@"ALT-"]?3:0;
    _modifier.selectedSegmentIndex=mod;
    [_modifier addTarget:self action:@selector(modifierChanged) forControlEvents:UIControlEventValueChanged];
    UIButtonConfiguration *keyConfig=[UIButtonConfiguration grayButtonConfiguration];
    keyConfig.baseForegroundColor=EdInk(0xffdfa3);
    keyConfig.image=[UIImage systemImageNamed:@"chevron.up.chevron.down"];
    keyConfig.imagePlacement=NSDirectionalRectEdgeTrailing; keyConfig.imagePadding=8;
    _keyButton=[UIButton buttonWithConfiguration:keyConfig primaryAction:nil];
    _keyButton.showsMenuAsPrimaryAction=YES;
    [_keyButton.widthAnchor constraintGreaterThanOrEqualToConstant:84].active=YES;
    UIStackView *keyRow=[[UIStackView alloc] initWithArrangedSubviews:@[_modifier,_keyButton]];
    keyRow.spacing=12; keyRow.alignment=UIStackViewAlignmentCenter;

    UIButton *game=[self action:@"Match what the key casts in game" symbol:@"sparkles" selector:@selector(useGame)];
    UIButton *photo=[self action:@"Choose a picture" symbol:@"photo" selector:@selector(choosePhoto)];
    UIButton *wowhead=[self action:@"Use a Wowhead link or spell ID" symbol:@"link" selector:@selector(askWowhead)];
    _status=[UILabel new];
    _status.font=[UIFont systemFontOfSize:15];
    _status.textColor=EdInk(0x9fb0c4);
    _status.numberOfLines=0;
    UIButtonConfiguration *resetConfig=[UIButtonConfiguration plainButtonConfiguration];
    resetConfig.title=@"Reset this button";
    resetConfig.baseForegroundColor=EdInk(0x9fb0c4);
    UIButton *reset=[UIButton buttonWithConfiguration:resetConfig primaryAction:nil];
    [reset addTarget:self action:@selector(resetSlot) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *stack=[[UIStackView alloc] initWithArrangedSubviews:@[bar,top,[self heading:@"Key it sends"],keyRow,
        [self heading:@"Picture"],game,photo,wowhead,_status,reset]];
    stack.axis=UILayoutConstraintAxisVertical; stack.spacing=12;
    [stack setCustomSpacing:20 afterView:bar];
    [stack setCustomSpacing:28 afterView:top];
    [stack setCustomSpacing:28 afterView:keyRow];
    [stack setCustomSpacing:24 afterView:_status];
    stack.translatesAutoresizingMaskIntoConstraints=NO;
    UIScrollView *scroll=[UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    UILayoutGuide *g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:g.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:g.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:g.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-24],
    ]];
    [self refresh];
}
- (void)refresh {
    _name.text=_slot.name?:[NSString stringWithFormat:@"The %@ button",AKDuoKeyLabel(_slot.key)];
    _preview.image=[_layout iconForSlot:_slot]?:_icon;
    UIButtonConfiguration *c=_keyButton.configuration;
    c.title=AKDuoKeyLabel([self baseKey]);
    _keyButton.configuration=c;
    NSMutableArray *items=[NSMutableArray new];
    __weak AKDuoSlotEditor *weakSelf=self;
    for (NSString *key in AKDuoBaseKeys()) {
        UIAction *a=[UIAction actionWithTitle:key image:nil identifier:nil handler:^(UIAction *action) { [weakSelf setBase:key]; }];
        if ([key isEqual:[self baseKey]]) a.state=UIMenuElementStateOn;
        [items addObject:a];
    }
    _keyButton.menu=[UIMenu menuWithTitle:@"Key" children:items];
}
- (void)setKey:(NSString *)key {
    AKDuoSlot *other=nil;
    for (AKDuoSlot *s in [_layout.left arrayByAddingObjectsFromArray:_layout.right])
        if (s!=_slot && [s.key isEqual:key]) other=s;
    _slot.key=key;
    _status.text=other?[NSString stringWithFormat:@"%@ is also on another button. Both will send it.",AKDuoKeyLabel(key)]:
        [NSString stringWithFormat:@"Sends %@. In game, put the spell you want on that key.",AKDuoKeyLabel(key)];
    [_layout save]; [self refresh]; if (_changed) _changed();
}
- (void)setBase:(NSString *)base { [self setKey:[[self modifierPrefix] stringByAppendingString:base]]; }
- (void)modifierChanged { [self setBase:[self baseKey]]; }
- (void)useGame {
    [NSFileManager.defaultManager removeItemAtPath:[NSString stringWithFormat:@"%@/slot-%@.png",[self folder],_slot.slot] error:nil];
    _slot.art=@"game";
    [_layout save];
    _status.text=_slot.action?@"Getting the icon from Wowhead…":@"The icon appears once the game says what this key casts.";
    if (_changed) _changed();
    if (!_slot.action) { [self refresh]; return; }
    [_layout fetchIconForAction:_slot.action completion:^(UIImage *icon, NSString *name) {
        self->_status.text=icon?@"Matched to the game.":@"Wowhead did not answer. Try again in a moment.";
        if (name) self->_slot.name=name;
        [self refresh]; if (self->_changed) self->_changed();
    }];
}
- (NSString *)folder { return [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/DuoControls"]; }
- (void)choosePhoto {
    PHPickerConfiguration *config=[PHPickerConfiguration new];
    config.filter=PHPickerFilter.imagesFilter;
    config.selectionLimit=1;
    PHPickerViewController *picker=[[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate=self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *provider=results.firstObject.itemProvider;
    if (![provider canLoadObjectOfClass:UIImage.class]) return;
    [provider loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading> object, NSError *error) {
        dispatch_async(dispatch_get_main_queue(),^{
            if (![object isKindOfClass:UIImage.class]) { self->_status.text=@"That picture could not be opened."; return; }
            [self->_layout setCustomImage:(UIImage *)object forSlot:self->_slot];
            self->_slot.name=nil;
            self->_status.text=@"Your picture is on this button.";
            [self refresh]; if (self->_changed) self->_changed();
        });
    }];
}
- (void)askWowhead {
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Wowhead link or spell ID"
        message:@"Paste a link like wowhead.com/classic/spell=853, or type a spell number." preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder=@"wowhead.com/classic/spell=853";
        field.keyboardType=UIKeyboardTypeURL;
        field.autocorrectionType=UITextAutocorrectionTypeNo;
        field.autocapitalizationType=UITextAutocapitalizationTypeNone;
        field.text=UIPasteboard.generalPasteboard.hasStrings && [UIPasteboard.generalPasteboard.string containsString:@"wowhead"]?
            UIPasteboard.generalPasteboard.string:nil;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert=alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Use it" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self useWowhead:weakAlert.textFields.firstObject.text];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)useWowhead:(NSString *)text {
    NSString *action=[AKDuoLayout actionFromWowheadText:text?:@""];
    if (!action) { _status.text=@"That did not look like a Wowhead spell or item. Try a link with spell= or item= in it."; return; }
    _status.text=@"Getting the icon from Wowhead…";
    [_layout fetchIconForAction:action completion:^(UIImage *icon, NSString *name) {
        if (!icon) { self->_status.text=@"Wowhead did not have an icon for that. Check the number and try again."; return; }
        [self->_layout setCustomImage:icon forSlot:self->_slot];
        self->_slot.name=name;
        [self->_layout save];
        self->_status.text=name?[NSString stringWithFormat:@"Now showing %@.",name]:@"Icon updated.";
        [self refresh]; if (self->_changed) self->_changed();
    }];
}
- (void)resetSlot {
    [_layout resetSlot:_slot];
    NSUInteger mod=[_slot.key hasPrefix:@"SHIFT-"]?1:0;
    _modifier.selectedSegmentIndex=mod;
    _status.text=@"Back to the original key and the game's icon.";
    [self refresh]; if (_changed) _changed();
}
- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }
@end
