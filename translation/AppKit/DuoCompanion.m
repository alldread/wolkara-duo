#import "DuoCompanion.h"
#import <WebKit/WebKit.h>
#import <arpa/inet.h>

static UIColor *Tint(void) { return [UIColor colorWithRed:1 green:.82 blue:.52 alpha:1]; }
static UIColor *Ocean(void) { return [UIColor colorWithRed:.03 green:.09 blue:.15 alpha:1]; }

static UIButton *Button(NSString *key, NSString *title, NSString *symbol, BOOL filled) {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    b.accessibilityIdentifier=[@"duo." stringByAppendingString:key];
    UIButtonConfiguration *config=filled?UIButtonConfiguration.filledButtonConfiguration:UIButtonConfiguration.tintedButtonConfiguration;
    config.baseForegroundColor=filled?Ocean():Tint();
    config.baseBackgroundColor=filled?Tint():[UIColor colorWithRed:.21 green:.56 blue:.83 alpha:1];
    config.title=title;
    config.image=[UIImage systemImageNamed:symbol];
    config.imagePadding=8;
    config.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
    b.configuration=config;
    return b;
}

// Only the two private Bobber endpoints installed by the owner, never an
// arbitrary web URL. Keep the addresses and the game independent of the build.
static NSArray<NSURL *> *Servers(NSString *folder) {
    NSData *file=[NSData dataWithContentsOfFile:[folder stringByAppendingPathComponent:@"Bobber.json"]];
    id list=file.length && file.length<1024?[NSJSONSerialization JSONObjectWithData:file options:0 error:NULL]:nil;
    NSMutableArray *result=[NSMutableArray array];
    if (![list isKindOfClass:NSArray.class]) return result;
    for (id value in list) {
        if (![value isKindOfClass:NSString.class]) continue;
        NSURL *url=[NSURL URLWithString:value];
        struct in_addr addr;
        if (![url.scheme isEqual:@"http"] || !url.host.length || url.user || url.password ||
            url.port.integerValue!=8197 || inet_pton(AF_INET,url.host.UTF8String,&addr)!=1) continue;
        uint32_t ip=ntohl(addr.s_addr);
        if ((ip>>16)==0xc0a8 || (ip>>22)==0x191) [result addObject:url];
    }
    return result;
}

@interface AKDuoCompanion () <WKNavigationDelegate>
@end

@implementation AKDuoCompanion {
    NSArray<NSURL *> *_servers;
    NSUInteger _index;
    UISegmentedControl *_tabs;
    UIButton *_resize, *_cast, *_hook, *_retry;
    UILabel *_title, *_haul, *_status;
    WKWebView *_web, *_art;
    NSString *_artPath;
    NSDictionary *_lastHaul;
    BOOL _received;
    NSURLSessionWebSocketTask *_socket;
    NSInteger _mode;
    BOOL _cover, _expanded;
    CAGradientLayer *_sky;
}
- (UILabel *)label:(CGFloat)size {
    UILabel *l=[UILabel new];
    l.font=[UIFont systemFontOfSize:size weight:UIFontWeightMedium];
    l.textColor=UIColor.whiteColor;
    l.numberOfLines=2;
    l.textAlignment=NSTextAlignmentCenter;
    l.adjustsFontSizeToFitWidth=YES;
    l.minimumScaleFactor=.78;
    [self addSubview:l];
    return l;
}
- (instancetype)initWithFolder:(NSString *)folder {
    if (!(self=[super initWithFrame:CGRectZero])) return nil;
    _servers=Servers(folder);
    _artPath=[folder stringByAppendingPathComponent:@"Fishing.html"];
    self.backgroundColor=Ocean();
    _sky=[CAGradientLayer layer];
    _sky.colors=@[(id)Ocean().CGColor,(id)[UIColor colorWithRed:.06 green:.23 blue:.31 alpha:1].CGColor,(id)Ocean().CGColor];
    [self.layer addSublayer:_sky];
    _tabs=[[UISegmentedControl alloc] initWithItems:@[@"Combat",@"Fishing",@"Auctions"]];
    _tabs.accessibilityIdentifier=@"duo.modes";
    _tabs.selectedSegmentTintColor=Tint();
    [_tabs setTitleTextAttributes:@{NSForegroundColorAttributeName:UIColor.whiteColor} forState:UIControlStateNormal];
    [_tabs setTitleTextAttributes:@{NSForegroundColorAttributeName:Ocean()} forState:UIControlStateSelected];
    [_tabs addTarget:self action:@selector(switchPanel) forControlEvents:UIControlEventValueChanged];
    [self addSubview:_tabs];
    _resize=Button(@"expand",@"Full screen",@"arrow.up.left.and.arrow.down.right",NO);
    [_resize addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
    _cast=Button(@"cast",@"Cast",@"fish.fill",YES);
    _hook=Button(@"hook",@"Reel In",@"hand.tap.fill",NO);
    for (UIButton *b in @[_cast,_hook]) [b addTarget:self action:@selector(fish:) forControlEvents:UIControlEventTouchUpInside];
    _retry=Button(@"retry",@"Retry",@"arrow.clockwise",NO);
    [_retry addTarget:self action:@selector(connect) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[_resize,_cast,_hook,_retry]) [self addSubview:v];
    _title=[self label:23]; _title.textColor=Tint();
    _haul=[self label:16];
    _status=[self label:14];
    _status.textColor=[UIColor colorWithWhite:.85 alpha:1];
    return self;
}
- (void)switchPanel { self.choose(_tabs.selectedSegmentIndex); }
- (void)toggle { self.expand(); }
- (void)fish:(UIButton *)sender {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    [_art evaluateJavaScript:sender==_cast?@"setCast('casting')":@"setCast('bite')" completionHandler:nil];
    self.press(sender==_cast?@"fish":@"interact");
}
- (void)disconnect {
    [_socket cancelWithCloseCode:NSURLSessionWebSocketCloseCodeNormalClosure reason:nil]; _socket=nil;
    _art.navigationDelegate=nil; [_art removeFromSuperview]; _art=nil;
    _lastHaul=nil;
    _web.navigationDelegate=nil;
    [_web stopLoading]; [_web removeFromSuperview]; _web=nil;
}
- (void)dealloc { [self disconnect]; }
- (void)showMode:(NSInteger)mode cover:(BOOL)cover expanded:(BOOL)expanded {
    BOOL changed=_mode!=mode;
    _mode=mode; _cover=cover; _expanded=expanded;
    self.hidden=!mode;
    [_tabs setTitle:cover?@"Game":@"Combat" forSegmentAtIndex:0];
    _tabs.selectedSegmentIndex=mode;
    _cast.hidden=_hook.hidden=_title.hidden=_haul.hidden=mode!=1;
    _resize.hidden=mode!=2 || cover;
    _resize.configuration=Button(@"expand",expanded?@"Split view":@"Full screen",
        expanded?@"arrow.down.right.and.arrow.up.left":@"arrow.up.left.and.arrow.down.right",NO).configuration;
    if (changed) [self connect];
    else if (_web) [self styleMarket];
    BOOL openWater=_cover && _mode==1 && _art;
    self.backgroundColor=openWater?UIColor.clearColor:Ocean();
    _sky.hidden=openWater;
    _tabs.backgroundColor=Ocean();
    if (_art) [self styleFish];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _sky.frame=self.bounds;
    CGFloat left=MAX(12,self.safeAreaInsets.left), right=MAX(12,self.safeAreaInsets.right);
    CGFloat w=self.bounds.size.width-left-right, top=MAX(8,self.safeAreaInsets.top);
    CGFloat h=self.bounds.size.height-top-MAX(10,self.safeAreaInsets.bottom);
    CGFloat mid=left+w*.5, tabs=MIN(414,w-(_resize.hidden?0:164));
    _tabs.frame=CGRectMake(_resize.hidden?mid-tabs/2:left,top+4,tabs,38);
    _resize.frame=CGRectMake(left+w-156,top,156,46);
    _web.frame=CGRectMake(left,top+54,w,MAX(0,h-54));
    CGFloat y=top+54, body=h-54;
    if (_mode==1) {
        if (_art) {
            _art.frame=CGRectMake(left,y,w,body);
            CGFloat width=w*(_cover?.34:.488);
            _cast.frame=CGRectMake(left,y+body*(_cover?.47:.26),width,body*(_cover?.50:.60));
            _hook.frame=CGRectOffset(_cast.frame,w-width,0);
            return;
        }
        CGFloat btn=MIN(212,w*.41), height=MIN(90,body*.28);
        _title.frame=CGRectMake(left,y+body*.06,w,32);
        _haul.frame=CGRectMake(left,y+body*.20,w,52);
        _cast.frame=CGRectMake(mid-btn-8,y+body*.48,btn,height);
        _hook.frame=CGRectMake(mid+8,y+body*.48,btn,height);
        _status.frame=CGRectMake(left,y+body*.79,w,42);
    } else {
        _status.frame=CGRectMake(left,y+body*.28,w,56);
    }
    _retry.frame=CGRectMake(mid-66,y+body*.56,132,46);
}
- (void)connect {
    [self disconnect]; _index=0;
    _status.hidden=_retry.hidden=YES;
    if (!_mode) return;
    if (_mode==1 && [NSFileManager.defaultManager fileExistsAtPath:_artPath]) {
        WKWebViewConfiguration *config=[WKWebViewConfiguration new];
        config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
        _art=[[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
        _art.opaque=NO;
        _art.backgroundColor=UIColor.clearColor;
        _art.scrollView.backgroundColor=UIColor.clearColor;
        _art.scrollView.bounces=NO;
        _art.scrollView.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
        _art.navigationDelegate=self;
        // Artwork has no script bridge to the game. The only input comes
        // from the two native buttons on top of their painted targets.
        [self insertSubview:_art belowSubview:_cast];
        NSURL *file=[NSURL fileURLWithPath:_artPath];
        [_art loadFileURL:file allowingReadAccessToURL:file];
    }
    _cast.configuration=_art?nil:Button(@"cast",@"Cast",@"fish.fill",YES).configuration;
    _hook.configuration=_art?nil:Button(@"hook",@"Reel In",@"hand.tap.fill",NO).configuration;
    _cast.accessibilityLabel=@"Cast";
    _hook.accessibilityLabel=@"Reel In";
    _title.hidden=_haul.hidden=_mode!=1 || _art;
    _title.text=@"Bobber";
    _haul.text=@"Connecting to your PC for catch history…";
    _status.hidden=(_art!=nil);
    _status.text=_mode==1?@"Cast and Hook control this Duo. New catches appear in WoW.":@"Opening Gold Remote on your PC…";
    [self tryServer];
}
- (void)tryServer {
    if (_index>=_servers.count) {
        if (_mode==1) _haul.text=@"PC history offline  ·  You can still fish here";
        else {
            _web.hidden=YES;
            _status.hidden=_retry.hidden=NO;
            _status.text=@"Gold Remote is offline. Check your PC and WiFi or Tailscale.";
        }
        return;
    }
    NSURL *base=_servers[_index++];
    if (_mode==1) {
        // Subscribe to existing Bobber history only. No commands, settings
        // changes, audio playback or game input sent to the desktop.
        NSURLComponents *url=[NSURLComponents componentsWithURL:base resolvingAgainstBaseURL:NO];
        url.scheme=@"ws"; url.path=@"/ws";
        _received=NO;
        _socket=[NSURLSession.sharedSession webSocketTaskWithRequest:[NSURLRequest requestWithURL:url.URL
            cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:5]];
        _socket.maximumMessageSize=1024*1024;
        [_socket resume]; [self receive:_socket];
        __weak AKDuoCompanion *owner=self;
        __weak NSURLSessionWebSocketTask *socket=_socket;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            AKDuoCompanion *panel=owner;
            if (panel && socket && panel->_socket==socket && !panel->_received) {
                [socket cancel]; panel->_socket=nil; [panel tryServer];
            }
        });
        return;
    }
    if (!_web) {
        WKWebViewConfiguration *config=[WKWebViewConfiguration new];
        config.websiteDataStore=WKWebsiteDataStore.nonPersistentDataStore;
        _web=[[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
        _web.navigationDelegate=self;
        _web.accessibilityIdentifier=@"duo.market";
        _web.hidden=YES;
        [self addSubview:_web]; [self setNeedsLayout];
    }
    NSURL *url=[NSURL URLWithString:@"/gold/?nofish#market" relativeToURL:base].absoluteURL;
    [_web loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:6]];
}
- (void)receive:(NSURLSessionWebSocketTask *)socket {
    __weak AKDuoCompanion *owner=self;
    [socket receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *msg,NSError *error) {
        dispatch_async(dispatch_get_main_queue(),^{
            AKDuoCompanion *panel=owner;
            if (!panel || panel->_socket!=socket) return;
            if (error) { panel->_socket=nil; [panel tryServer]; return; }
            panel->_received=YES;
            if (msg.type==NSURLSessionWebSocketMessageTypeString) {
                id state=[NSJSONSerialization JSONObjectWithData:[msg.string dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL];
                if ([state isKindOfClass:NSDictionary.class]) {
                    if ([state[@"t"] isEqual:@"s"]) [panel showHaul:state];
                    if ([state[@"t"] isEqual:@"a"] && [state[@"kind"] isEqual:@"caught"]) {
                        [panel->_art callAsyncJavaScript:@"landed(m)" arguments:@{@"m":state} inFrame:nil
                            inContentWorld:WKContentWorld.pageWorld completionHandler:nil];
                    }
                }
            }
            [panel receive:socket];
        });
    }];
}
- (void)styleFish {
    [_art evaluateJavaScript:_cover?@"document.body.classList.add('cover')":@"document.body.classList.remove('cover')" completionHandler:nil];
    if (_lastHaul) [_art callAsyncJavaScript:@"render(s)" arguments:@{@"s":_lastHaul} inFrame:nil
        inContentWorld:WKContentWorld.pageWorld completionHandler:nil];
}
- (void)showHaul:(NSDictionary *)state {
    if (_art) {
        NSArray *items=[state[@"haul"] isKindOfClass:NSArray.class]?state[@"haul"]:@[];
        NSDictionary *haul=@{@"haul":items,@"caught":state[@"caught"]?:@0};
        if (![haul isEqual:_lastHaul]) { _lastHaul=haul; [self styleFish]; }
        return;
    }
    NSMutableArray *items=[NSMutableArray array];
    if ([state[@"haul"] isKindOfClass:NSArray.class]) for (id row in state[@"haul"]) {
        if (![row isKindOfClass:NSDictionary.class] || ![row[@"n"] isKindOfClass:NSString.class] ||
            ![row[@"c"] isKindOfClass:NSNumber.class]) continue;
        [items addObject:[NSString stringWithFormat:@"%@ ×%@",row[@"n"],row[@"c"]]];
        if (items.count==4) break;
    }
    _title.text=[NSString stringWithFormat:@"Bobber   ·   %@ caught on PC",state[@"caught"]?:@0];
    _haul.text=items.count?[items componentsJoinedByString:@"    ·    "]:@"No catches in the PC session";
}
- (void)webView:(WKWebView *)web decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *url=action.request.URL;
    if (web==_art) {
        BOOL local=url.isFileURL && [url.path isEqual:_artPath];
        decisionHandler(local?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
        return;
    }
    NSURL *base=_servers[_index-1];
    BOOL valid=[url.host isEqual:base.host] && [url.port isEqual:base.port] && [url.scheme isEqual:base.scheme] &&
        [url.path isEqual:@"/gold"] && [url.query isEqual:@"nofish"];
    decisionHandler(valid?WKNavigationActionPolicyAllow:WKNavigationActionPolicyCancel);
}
- (void)styleMarket {
    // Retain the search, scroll position and open item when expanding.
    NSString *style=@"#fishLink{display:none!important}body.lite #now,body.lite #desk,body.lite #alertsBox,body.lite footer{display:none!important}body.lite .top{padding-top:0;min-height:38px}body.lite .panel{padding-top:8px}";
    NSString *js=[NSString stringWithFormat:@"(()=>{let s=document.getElementById('duoStyle')||document.createElement('style');s.id='duoStyle';s.textContent='%@';document.head.appendChild(s);document.body.classList.toggle('lite',%@)})()",style,_expanded?@"false":@"true"];
    [_web evaluateJavaScript:js completionHandler:nil];
}
- (void)webView:(WKWebView *)view didFinishNavigation:(WKNavigation *)navigation {
    if (view==_art) { [self styleFish]; return; }
    [self styleMarket];
    _status.hidden=YES; view.hidden=NO;
}
- (void)webView:(WKWebView *)view didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (view==_art) { [self fallback]; return; }
    if (error.code!=NSURLErrorCancelled) [self tryServer];
}
- (void)webView:(WKWebView *)view didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (view==_art) { [self fallback]; return; }
    if (error.code!=NSURLErrorCancelled) [self tryServer];
}
- (void)fallback {
    _artPath=@"";
    [self connect];
    [self setNeedsLayout];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)view {
    if (view==_art) [self fallback]; else [self connect];
}
@end
