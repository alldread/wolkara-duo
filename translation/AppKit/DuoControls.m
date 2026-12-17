#import "DuoControls.h"
#import "DuoCompanion.h"
#import "TouchHaptics.h"
#import "DuoLink.h"
#import "DuoLayout.h"
#import "DuoEditor.h"

// Motion tokens. Cooldowns and the swing are time itself, so they run linear.
// The ready and swing glints fire many times a session: short and small.
static const CFTimeInterval AKDuoGlint=0.28;     // ready flash and swing flash
static const CFTimeInterval AKDuoFade=0.20;      // swing ring appearing or leaving
static const CFTimeInterval AKDuoGCD=1.6;        // anything this short is the global cooldown
static CAMediaTimingFunction *AKDuoEaseOut(void) {
    return [CAMediaTimingFunction functionWithControlPoints:0.32:0.72:0:1];
}

static UIColor *Ink(unsigned rgb) {
    return [UIColor colorWithRed:(rgb>>16)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

static void Wash(UIBezierPath *path, NSArray<UIColor *> *colors, BOOL radial) {
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    CGContextSaveGState(ctx);
    [path addClip];
    NSMutableArray *stops=[NSMutableArray new];
    for (UIColor *c in colors) [stops addObject:(id)c.CGColor];
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGGradientRef g=CGGradientCreateWithColors(space,(__bridge CFArrayRef)stops,NULL);
    CGRect b=path.bounds;
    CGPoint center=CGPointMake(CGRectGetMidX(b),CGRectGetMidY(b));
    if (radial) CGContextDrawRadialGradient(ctx,g,center,0,center,MAX(b.size.width,b.size.height)/2,kCGGradientDrawsAfterEndLocation);
    else CGContextDrawLinearGradient(ctx,g,b.origin,CGPointMake(b.origin.x,CGRectGetMaxY(b)),0);
    CGGradientRelease(g); CGColorSpaceRelease(space); CGContextRestoreGState(ctx);
}
static UIBezierPath *Circle(CGPoint center, CGFloat r) {
    return [UIBezierPath bezierPathWithOvalInRect:CGRectMake(center.x-r,center.y-r,r*2,r*2)];
}
static void Stroke(UIBezierPath *path, UIColor *color, CGFloat width) {
    [color setStroke]; path.lineWidth=width; [path stroke];
}
static void Line(CGFloat x, CGFloat y, CGFloat a, CGFloat b, UIColor *color) {
    UIBezierPath *p=[UIBezierPath bezierPath]; [p moveToPoint:CGPointMake(x,y)];
    [p addLineToPoint:CGPointMake(a,b)]; Stroke(p,color,1);
}
static NSArray *GoldMetal(void) {
    return @[Ink(0xffeda8),Ink(0xc89954),Ink(0x76502b),Ink(0xe7bc73),Ink(0x67412d)];
}
static void Label(NSString *text, CGPoint center, UIFont *font, UIColor *ink) {
    NSDictionary *attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:ink};
    CGSize size=[text sizeWithAttributes:attrs];
    [text drawAtPoint:CGPointMake(center.x-size.width/2,center.y-size.height/2) withAttributes:attrs];
}
static void Symbol(NSString *name, CGPoint center, CGFloat size, UIColor *color) {
    UIImage *img=[UIImage systemImageNamed:name withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:size weight:UIImageSymbolWeightMedium]];
    [[img imageWithTintColor:color renderingMode:UIImageRenderingModeAlwaysOriginal]
        drawAtPoint:CGPointMake(center.x-img.size.width/2,center.y-img.size.height/2)];
}
static void Halo(CGPoint center, CGFloat r, UIColor *tint) {
    Wash(Circle(center,r),@[[tint colorWithAlphaComponent:.26],[tint colorWithAlphaComponent:0]],YES);
}
static void Crest(CGPoint center, CGFloat scale) {
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx,center.x,center.y);
    CGContextScaleCTM(ctx,scale,scale);
    Halo(CGPointZero,64,Ink(0x4a9bec));
    for (int side=-1;side<=1;side+=2) {
        CGContextSaveGState(ctx);
        CGContextScaleCTM(ctx,side,1);
        for (int j=0;j<4;j++) {
            UIBezierPath *p=[UIBezierPath bezierPath];
            CGFloat y=-10+6*j, w=64-10*j;
            [p moveToPoint:CGPointMake(12,y)];
            [p addLineToPoint:CGPointMake(w,y-9+j)];
            [p addQuadCurveToPoint:CGPointMake(w-11,y-1+j) controlPoint:CGPointMake(w-4,y-3+j)];
            [p addLineToPoint:CGPointMake(12,y+5)];
            [p closePath]; Wash(p,GoldMetal(),NO);
        }
        CGContextRestoreGState(ctx);
    }
    UIBezierPath *shield=[UIBezierPath bezierPath];
    [shield moveToPoint:CGPointMake(0,-22)];
    [shield addLineToPoint:CGPointMake(19,-15)]; [shield addLineToPoint:CGPointMake(17,6)];
    [shield addQuadCurveToPoint:CGPointMake(0,24) controlPoint:CGPointMake(15,17)];
    [shield addQuadCurveToPoint:CGPointMake(-17,6) controlPoint:CGPointMake(-15,17)];
    [shield addLineToPoint:CGPointMake(-19,-15)]; [shield closePath];
    Wash(shield,GoldMetal(),NO);
    [shield applyTransform:CGAffineTransformMakeScale(.82,.82)];
    Wash(shield,@[Ink(0x4a82bb),Ink(0x183550),Ink(0x0c172a)],NO);
    Stroke(shield,Ink(0x4a351c),1.4);
    UIBezierPath *star=[UIBezierPath bezierPath];
    for (int i=0;i<16;i++) {
        CGFloat r=i%2?3:(i%4?7:13), a=i*M_PI/8;
        CGPoint pt=CGPointMake(cos(a)*r*.82,sin(a)*r-1);
        if (i) [star addLineToPoint:pt]; else [star moveToPoint:pt];
    }
    [star closePath]; Wash(star,@[Ink(0xfffedd),Ink(0xffdb79)],NO);
    CGContextRestoreGState(ctx);
}

@interface AKDuoGround : UIView
@property(nonatomic) CGFloat unit;
@property(nonatomic) CGFloat axisY;
@property(nonatomic) CGFloat header;
@end
@implementation AKDuoGround
- (void)drawRect:(CGRect)rect {
    CGFloat width=self.bounds.size.width, mid=width/2, u=_unit;
    Wash([UIBezierPath bezierPathWithRect:self.bounds],@[Ink(0x182537),Ink(0x0c1321),Ink(0x050910)],NO);
    for (int side=-1;side<=1;side+=2) {
        CGPoint c=CGPointMake(mid+side*194*u,_axisY);
        Halo(c,201*u,Ink(side<0?0x316298:0x896439));
        for (NSNumber *radius in @[@84,@89,@118,@120,@155,@159])
            Stroke(Circle(c,radius.doubleValue*u),[Ink(0xb6a47e) colorWithAlphaComponent:.25],.75);
        for (int i=0;i<96;i++) {
            CGFloat a=i*M_PI/48, l=(i%4?92:97)*u;
            Line(c.x+cos(a)*89*u,c.y+sin(a)*89*u,c.x+cos(a)*l,c.y+sin(a)*l,
                 [Ink(0xdaba79) colorWithAlphaComponent:i%4?.18:.45]);
        }
        for (int i=0;i<3;i++) {
            CGFloat y=_header+3*i;
            Line(mid+side*69*u,y,mid+side*(mid-12-13*i),y,Ink(i?0x403628:0x8d7347));
        }
    }
    for (int side=-1;side<=1;side+=2) {
        CGFloat y=_axisY+side*82*u;
        Line(mid,_axisY+side*56*u,mid,y+side*45*u,Ink(0x695438));
        for (int i=0;i<3;i++) {
            UIBezierPath *d=[UIBezierPath bezierPathWithRect:CGRectMake(-3,-3,6,6)];
            CGAffineTransform t=CGAffineTransformMakeTranslation(mid,y+i*side*15*u);
            [d applyTransform:CGAffineTransformRotate(t,M_PI_4)];
            Wash(d,GoldMetal(),NO);
        }
    }
    Crest(CGPointMake(mid,_header*.57),MIN(u,1.0));
}
@end

@interface AKDuoKey : UIButton
@property(nonatomic,copy) NSString *key, *caption, *glyph;
@property(nonatomic,strong) UIImage *icon;
@property(nonatomic) BOOL combat, spell, silver, editing;
@property(nonatomic,strong) AKDuoSlot *slot;
@property(nonatomic) CFTimeInterval cooldownEnd, cooldownDuration;
- (void)glint;
@end
@implementation AKDuoKey
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted]; [self setNeedsDisplay];
}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {
    if (!_combat) return [super pointInside:p withEvent:event];
    return hypot(p.x-CGRectGetMidX(self.bounds),p.y-CGRectGetMidY(self.bounds)) <= MAX(22,CGRectGetWidth(self.bounds)/2+2);
}
- (void)drawRect:(CGRect)rect {
    CGPoint c=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
    UIColor *light=Ink(self.highlighted?0xffffff:0xffdfa3);
    if (!_combat) {
        Symbol(_glyph,CGPointMake(c.x,c.y-8),19,light);
        Label(_caption,CGPointMake(c.x,c.y+13),[UIFont systemFontOfSize:11 weight:UIFontWeightMedium],Ink(0xe1e4eb));
        return;
    }
    CGFloat r=c.x-2;
    NSArray *metal=_silver?@[Ink(0xf1f6ff),Ink(0x9fbfe8),Ink(0x435678),Ink(0xadcef8),Ink(0x283b58)]:GoldMetal();
    Wash(Circle(c,r),metal,NO);
    Wash(Circle(c,r-3),@[Ink(0x070c16),Ink(0x263044)],NO);
    if (_icon) {
        CGContextRef ctx=UIGraphicsGetCurrentContext();
        CGContextSaveGState(ctx); [Circle(c,r-5) addClip];
        CGFloat s=(r-5)*2.04;
        [_icon drawInRect:CGRectMake(c.x-s*.5,c.y-s*.5,s,s)];
        CGContextRestoreGState(ctx);
        Stroke(Circle(c,r-5),[light colorWithAlphaComponent:.56],.8);
    } else if (_glyph) {
        BOOL use=[_key isEqual:@"interact"];
        Wash(Circle(c,r-5),use?@[Ink(0x835530),Ink(0x301d18)]:@[Ink(0x304563),Ink(0x101e31)],NO);
        Symbol(_glyph,CGPointMake(c.x,c.y-6),r*.63,light);
        Label(_caption,CGPointMake(c.x,c.y+r*.43),[UIFont systemFontOfSize:MAX(10,r*.29) weight:UIFontWeightSemibold],light);
    } else Label(_caption,c,[UIFont boldSystemFontOfSize:17],light);
    if (_spell) [self drawCooldown:c radius:r-5];
    if (_spell && _icon) {
        CGFloat h=MIN(19,r*.61), w=_silver?h*1.65:h*1.18;
        UIBezierPath *badge=[UIBezierPath bezierPathWithRoundedRect:CGRectMake(c.x-w/2,2*c.y-h-1,w,h) cornerRadius:h*.38];
        [Ink(0x0a111e) setFill]; [badge fill]; Stroke(badge,metal[1],1);
        Label(_caption,CGPointMake(c.x,2*c.y-h/2-1),[UIFont systemFontOfSize:h*.74 weight:UIFontWeightBold],Ink(0xfff5de));
    }
    if (self.highlighted) {
        [[UIColor.whiteColor colorWithAlphaComponent:.3] setFill]; [Circle(c,r) fill];
        Stroke(Circle(c,r),UIColor.whiteColor,2);
    }
    if (_editing && _spell) {
        CGPoint p=CGPointMake(c.x+r*.74,c.y-r*.74);
        CGFloat pr=MAX(8,r*.25);
        Wash(Circle(p,pr),GoldMetal(),NO);
        Wash(Circle(p,pr-1.5),@[Ink(0x2a3d58),Ink(0x0c1626)],NO);
        Symbol(@"pencil",p,pr*.95,Ink(0xffdfa3));
    }
}
- (void)drawCooldown:(CGPoint)c radius:(CGFloat)ir {
    CFTimeInterval left=_cooldownEnd-CACurrentMediaTime();
    if (_cooldownDuration<=0 || left<=0) return;
    BOOL gcd=_cooldownDuration<=AKDuoGCD;
    CGFloat elapsed=1-MIN(1,left/_cooldownDuration);
    CGFloat from=-M_PI_2+2*M_PI*elapsed, to=-M_PI_2+2*M_PI;
    // The dark part shrinks clockwise from twelve, like the game's own bars.
    UIBezierPath *wedge=[UIBezierPath bezierPath];
    [wedge moveToPoint:c];
    [wedge addArcWithCenter:c radius:ir startAngle:from endAngle:to clockwise:YES];
    [wedge closePath];
    [[UIColor colorWithRed:.02 green:.04 blue:.08 alpha:gcd?.42:.66] setFill];
    [wedge fill];
    if (gcd) return;
    CGPoint tip=CGPointMake(c.x+cos(from)*ir,c.y+sin(from)*ir);
    UIBezierPath *hand=[UIBezierPath bezierPath];
    [hand moveToPoint:c]; [hand addLineToPoint:tip];
    Stroke(hand,[Ink(0xffd27a) colorWithAlphaComponent:.85],1.4);
    Halo(tip,6,Ink(0xffe7a8));
    [Ink(0xfff4d6) setFill]; [Circle(tip,1.8) fill];
    NSString *text=left>=60?[NSString stringWithFormat:@"%dm",(int)ceil(left/60)]:
        left<3?[NSString stringWithFormat:@"%.1f",left]:[NSString stringWithFormat:@"%d",(int)ceil(left)];
    UIFont *font=[UIFont monospacedDigitSystemFontOfSize:MAX(12,ir*(text.length>2?.50:.64)) weight:UIFontWeightBold];
    UIFontDescriptor *rounded=[font.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    if (rounded) font=[UIFont fontWithDescriptor:rounded size:font.pointSize];
    NSShadow *shade=[NSShadow new];
    shade.shadowColor=[UIColor colorWithWhite:0 alpha:.95]; shade.shadowBlurRadius=3; shade.shadowOffset=CGSizeZero;
    NSDictionary *attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:Ink(left<3?0xffd27a:0xffffff),
                          NSStrokeColorAttributeName:[UIColor colorWithWhite:0 alpha:.85],NSStrokeWidthAttributeName:@-2,
                          NSShadowAttributeName:shade};
    CGSize size=[text sizeWithAttributes:attrs];
    [text drawAtPoint:CGPointMake(c.x-size.width/2,c.y-size.height/2-ir*.08) withAttributes:attrs];
}
- (void)glint {
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    CGPoint c=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
    CAShapeLayer *ring=[CAShapeLayer layer];
    ring.frame=self.bounds;
    ring.path=Circle(c,c.x-3).CGPath;
    ring.fillColor=UIColor.clearColor.CGColor;
    ring.strokeColor=Ink(0xffe7a8).CGColor;
    ring.lineWidth=3;
    ring.shadowColor=Ink(0xffd27a).CGColor; ring.shadowOpacity=1; ring.shadowRadius=6; ring.shadowOffset=CGSizeZero;
    ring.opacity=0;
    [self.layer addSublayer:ring];
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ [ring removeFromSuperlayer]; }];
    CABasicAnimation *grow=[CABasicAnimation animationWithKeyPath:@"transform.scale"];
    grow.fromValue=@1; grow.toValue=@1.18;
    CABasicAnimation *fade=[CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue=@1; fade.toValue=@0;
    CAAnimationGroup *group=[CAAnimationGroup animation];
    group.animations=@[grow,fade]; group.duration=AKDuoGlint; group.timingFunction=AKDuoEaseOut();
    [ring addAnimation:group forKey:@"glint"];
    [CATransaction commit];
}
@end

// The auto attack swing: a gold ring around Interact fills once per swing and
// glints when the swing lands. Hidden while auto attack is off.
@interface AKDuoSwing : UIView
@property(nonatomic) BOOL active;
@property(nonatomic) CFTimeInterval speed, start, lastHit;
- (void)tick;
- (void)glint;
@end
@implementation AKDuoSwing {
    NSInteger _cycle;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.userInteractionEnabled=NO; self.opaque=NO; self.alpha=0;
        self.contentMode=UIViewContentModeRedraw;
        self.isAccessibilityElement=NO;
    }
    return self;
}
- (void)setActive:(BOOL)active {
    if (_active==active) return;
    _active=active; _cycle=-1;
    [UIView animateWithDuration:AKDuoFade delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self.alpha=active?1:0; } completion:nil];
}
- (void)tick {
    if (!_active || _speed<=0) return;
    CFTimeInterval now=CACurrentMediaTime();
    NSInteger cycle=(NSInteger)floor((now-_start)/_speed);
    // Without hit reports the ring keeps the weapon's rhythm and glints on each lap.
    if (_cycle>=0 && cycle!=_cycle && now-_lastHit>_speed*1.5) [self glint];
    _cycle=cycle;
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    if (!_active || _speed<=0) return;
    CGPoint c=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
    CGFloat r=c.x-5;
    CGFloat p=fmod(CACurrentMediaTime()-_start,_speed)/_speed;
    if (p<0) p+=1;
    Stroke(Circle(c,r),[Ink(0xb6a47e) colorWithAlphaComponent:.28],2.5);
    CGFloat from=-M_PI_2, to=-M_PI_2+2*M_PI*p;
    UIBezierPath *arc=[UIBezierPath bezierPathWithArcCenter:c radius:r startAngle:from endAngle:to clockwise:YES];
    arc.lineCapStyle=kCGLineCapRound;
    Stroke(arc,Ink(0xffd27a),3);
    CGPoint head=CGPointMake(c.x+cos(to)*r,c.y+sin(to)*r);
    Halo(head,9,Ink(0xffe7a8));
    [Ink(0xfff8e6) setFill]; [Circle(head,2.6) fill];
}
- (void)glint {
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    CGPoint c=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
    CAShapeLayer *ring=[CAShapeLayer layer];
    ring.frame=self.bounds; ring.path=Circle(c,c.x-5).CGPath;
    ring.fillColor=UIColor.clearColor.CGColor; ring.strokeColor=Ink(0xfff1c9).CGColor; ring.lineWidth=3.5;
    ring.shadowColor=Ink(0xffd27a).CGColor; ring.shadowOpacity=1; ring.shadowRadius=8; ring.shadowOffset=CGSizeZero;
    ring.opacity=0;
    [self.layer addSublayer:ring];
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ [ring removeFromSuperlayer]; }];
    CABasicAnimation *grow=[CABasicAnimation animationWithKeyPath:@"transform.scale"];
    grow.fromValue=@1; grow.toValue=@1.14;
    CABasicAnimation *fade=[CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue=@.95; fade.toValue=@0;
    CAAnimationGroup *group=[CAAnimationGroup animation];
    group.animations=@[grow,fade]; group.duration=AKDuoGlint; group.timingFunction=AKDuoEaseOut();
    [ring addAnimation:group forKey:@"glint"];
    [CATransaction commit];
}
@end

@interface AKDuoStick : UIControl
@property(nonatomic,weak) id<AKDuoInput> sink;
@property(nonatomic,strong) AKTouchHaptics *haptics;
@property(nonatomic) BOOL vertical;

@end

@implementation AKDuoStick {
    UIView *_cap;
    NSString *_held;
    CGPoint _position;
    NSTimer *_lookTimer;
    CFTimeInterval _lastLook;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.backgroundColor=Ink(0x080f1b);
        self.clipsToBounds=YES;
        self.layer.borderColor=Ink(0x8b714b).CGColor;
        self.layer.borderWidth=1.5;
        _cap=[UIView new];
        UIImageView *grip=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle.grid.3x3.fill"]];
        grip.contentMode=UIViewContentModeCenter;
        grip.tintColor=Ink(0xa5b6c9);
        grip.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
        grip.frame=_cap.bounds;
        [_cap addSubview:grip];
        _cap.userInteractionEnabled=NO;
        _cap.backgroundColor=Ink(0x2d4056);
        _cap.layer.borderWidth=2;
        _cap.layer.borderColor=Ink(0xc2a16c).CGColor;
        _cap.layer.shadowColor=UIColor.blackColor.CGColor;
        _cap.layer.shadowOpacity=0.85;
        _cap.layer.shadowOffset=CGSizeMake(0,4);
        _cap.layer.shadowRadius=4;
        [self addSubview:_cap];
        self.contentMode=UIViewContentModeRedraw;
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat r=CGRectGetMidX(self.bounds), side=0.90*r;
    self.layer.cornerRadius=r;
    _cap.bounds=CGRectMake(0,0,side,side);
    _cap.layer.cornerRadius=side/2;
    _cap.center=CGPointMake(r+_position.x*r*.48,r+_position.y*r*.48);
}
- (void)drawRect:(CGRect)rect {
    CGFloat r=CGRectGetMidX(self.bounds);
    CGPoint c=CGPointMake(r,r);
    Wash(Circle(c,r),GoldMetal(),NO);
    Wash(Circle(c,r-3),@[Ink(0x040912),Ink(0x24354d),Ink(0x070d18)],YES);
    Stroke(Circle(c,r*.56),Ink(0x53647d),1);
    for (int i=-1;i<=1;i+=2) {
        if (_vertical) Line(r+i*r*.73,r-7,r+i*r*.73,r+7,Ink(0x948461));
        else Symbol(i<0?@"chevron.up":@"chevron.down",CGPointMake(r,r+i*r*.74),13,Ink(0xb5d9ff));
    }
    [Ink(0x354357) setStroke];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds,6,6)] stroke];
    for (int side=-1;side<=1;side+=2) {
        UIBezierPath *arrow=[UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(-8,4)];
        [arrow addLineToPoint:CGPointMake(0,-3)];
        [arrow addLineToPoint:CGPointMake(8,4)];
        arrow.lineWidth=3;
        arrow.lineJoinStyle=kCGLineJoinRound;
        arrow.lineCapStyle=kCGLineCapRound;
        CGAffineTransform t=CGAffineTransformMakeTranslation(r+(_vertical?0:side*r*.74),r+(_vertical?side*r*.74:0));
        [arrow applyTransform:CGAffineTransformRotate(t,_vertical?(side==1?M_PI:0):side*M_PI_2)];
        [Ink(0xf0cd8c) setStroke];
        [arrow stroke];
    }
}
- (void)lookStep {
    CFTimeInterval now=CACurrentMediaTime();
    CGFloat dt=MIN(.05,now-_lastLook);
    _lastLook=now;
    // Only while the thumb is deflected. Fine adjustments near the centre.
    CGFloat x=_position.x, y=_position.y;
    [_sink duoLookBy:CGPointMake(x*fabs(x)*680*dt,y*fabs(y)*420*dt)];
}
- (void)moveTo:(CGPoint)position {
    CGFloat length=hypot(position.x,position.y);
    if (!isfinite(length)) { position=CGPointZero; length=0; }
    _position=CGPointMake(position.x/MAX(1,length),position.y/MAX(1,length));
    // Sideways turns with A/D. Tilt vertically to engage mouse look until
    // the stick returns to centre. Never hold a turn key during mouse look.
    BOOL look=!_vertical && (_lookTimer ? length>.20 : fabs(_position.y)>.42);
    CGFloat axis=look?0:(_vertical?_position.y:_position.x);
    NSString *negative=_vertical?@"w":@"a", *positive=_vertical?@"s":@"d";
    NSString *next=axis < -.30?negative:axis > .30?positive:nil;
    if (!next && ((_held==positive && axis>.16) || (_held==negative && axis<-.16))) next=_held;
    if (_held!=next) {
        if (_held) [_sink duoDirection:_held down:NO];
        _held=next;
        if (_held) [_sink duoDirection:_held down:YES];
    }
    if (look && !_lookTimer) {
        [_sink duoLook:YES];
        _lastLook=CACurrentMediaTime();
        __weak AKDuoStick *weakSelf=self;
        _lookTimer=[NSTimer timerWithTimeInterval:1.0/60 repeats:YES block:^(NSTimer *timer) {
            AKDuoStick *stick=weakSelf;
            if (stick) [stick lookStep]; else [timer invalidate];
        }];
        [NSRunLoop.mainRunLoop addTimer:_lookTimer forMode:NSRunLoopCommonModes];
    } else if (!look && _lookTimer) {
        [_lookTimer invalidate]; _lookTimer=nil;
        [_sink duoLook:NO];
    }
    _cap.backgroundColor=Ink(look?0x346792:_held?0x486788:0x2d4056);
    [_haptics stickMoved:_position left:_vertical];
    [self setNeedsLayout];
}
- (void)track:(UITouch *)touch {
    CGPoint p=[touch locationInView:self];
    CGFloat r=CGRectGetMidX(self.bounds), travel=MAX(1,r*.60);
    [self moveTo:CGPointMake(_vertical?0:(p.x-r)/travel,(p.y-r)/travel)];
}
- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self track:touch]; return YES;
}
- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self track:touch]; return YES;
}
- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self moveTo:CGPointZero];
}
- (void)cancelTrackingWithEvent:(UIEvent *)event {
    [self moveTo:CGPointZero];
    [super cancelTrackingWithEvent:event];
}
@end

@implementation AKDuoSurface {
    UIView<AKDuoInput> *_host;
    AKDuoGround *_deck;
    AKDuoStick *_walk, *_turn;
    AKTouchHaptics *_haptics;
    NSArray<AKDuoKey *> *_utility, *_left, *_right;
    AKDuoKey *_target, *_jump, *_interact, *_zoomIn, *_zoomOut;
    NSString *_folder;
    BOOL _folded, _cover, _expanded;
    NSInteger _mode;
    UIButton *_modes, *_coverButton;
    UISegmentedControl *_picker;
    AKDuoCompanion *_companion;
    NSTimer *_monitor;
    AKDuoLayout *_layout;
    AKDuoSwing *_swing;
    CADisplayLink *_clock;
    NSString *_linkMode;
    NSMutableDictionary<NSString *,NSNumber *> *_baseCooldown;
    BOOL _editing;
    UILabel *_editNote;
    UIButton *_editDone, *_editOpen;
}
- (AKDuoKey *)button:(NSString *)key title:(NSString *)title symbol:(NSString *)symbol {
    AKDuoKey *button=[[AKDuoKey alloc] initWithFrame:CGRectZero];
    button.key=key; button.caption=title; button.glyph=symbol;
    button.accessibilityIdentifier=[@"duo." stringByAppendingString:key];
    button.accessibilityLabel=title;
    button.contentMode=UIViewContentModeRedraw;
    button.opaque=NO;
    [button addTarget:self action:@selector(press:) forControlEvents:UIControlEventTouchUpInside];
    [_deck addSubview:button];
    return button;
}
- (void)press:(AKDuoKey *)button {
    if (_editing) {
        if (button.spell) [self editSlot:button];
        return;
    }
    [_haptics buttonPressed];
    if (button.menu) return;
    if (!button.slot) { [_host duoAction:button.key]; return; }
    [_host duoAction:[@"key:" stringByAppendingString:button.slot.key]];
    // Last resort when the game keeps cooldowns from the addon in combat:
    // time them from the press, using the spell's own cooldown length.
    if ([_linkMode isEqual:@"tap"]) {
        CFTimeInterval now=CACurrentMediaTime();
        double base=_baseCooldown[button.slot.key].doubleValue;
        if (base>AKDuoGCD) [self cool:button remaining:base duration:base now:now];
        for (AKDuoKey *other in [_left arrayByAddingObjectsFromArray:_right])
            if (other.cooldownEnd-now<1.5) [self cool:other remaining:1.5 duration:1.5 now:now];
    }
}
- (AKDuoKey *)buttonForBinding:(NSString *)key {
    for (AKDuoKey *button in [_left arrayByAddingObjectsFromArray:_right]) if ([button.slot.key isEqual:key]) return button;
    return nil;
}
- (void)cool:(AKDuoKey *)button remaining:(double)remaining duration:(double)duration now:(CFTimeInterval)now {
    BOOL wasLong=button.cooldownEnd>now && button.cooldownDuration>AKDuoGCD;
    if (remaining<=0 || duration<=0) {
        button.cooldownEnd=0; button.cooldownDuration=0;
        if (wasLong) [button glint];
    } else {
        button.cooldownEnd=now+remaining; button.cooldownDuration=MAX(duration,remaining);
    }
    [button setNeedsDisplay];
    [self runClock];
}
- (void)linked:(NSNotification *)note {
    NSString *kind=note.userInfo[@"kind"];
    NSArray<NSString *> *fields=note.userInfo[@"fields"];
    CFTimeInterval now=[note.userInfo[@"time"] doubleValue];
    if ([kind isEqual:@"mode"] && fields.count) _linkMode=[fields[0] copy];
    else if ([kind isEqual:@"cd"]) {
        for (NSString *field in fields) {
            NSArray *v=[field componentsSeparatedByString:@":"];
            if (v.count<3) continue;
            AKDuoKey *button=[self buttonForBinding:v[0]];
            if (button) [self cool:button remaining:[v[1] doubleValue] duration:[v[2] doubleValue] now:now];
        }
    } else if ([kind isEqual:@"gcd"] && fields.count) {
        double gcd=[fields[0] doubleValue];
        for (AKDuoKey *button in [_left arrayByAddingObjectsFromArray:_right])
            if (button.cooldownEnd-now<gcd) [self cool:button remaining:gcd duration:gcd now:now];
    } else if ([kind isEqual:@"slot"]) {
        BOOL changed=NO;
        for (NSString *field in fields) {
            NSArray<NSString *> *v=[field componentsSeparatedByString:@":"];
            if (v.count<2) continue;
            if (v.count>2) _baseCooldown[v[0]]=@([v[2] doubleValue]/1000);
            AKDuoKey *button=[self buttonForBinding:v[0]];
            AKDuoSlot *slot=button.slot;
            NSString *action=v[1].length>1?v[1]:nil;
            if (!slot || [slot.action isEqual:action] || (!slot.action && !action)) continue;
            slot.action=action; slot.name=nil; changed=YES;
            if (!action || [slot.art isEqual:@"custom"]) continue;
            __weak AKDuoKey *weakButton=button;
            __weak AKDuoLayout *layout=_layout;
            [_layout fetchIconForAction:action completion:^(UIImage *icon, NSString *name) {
                AKDuoKey *b=weakButton;
                if (!b || ![b.slot.action isEqual:action]) return;
                if (name) { b.slot.name=name; b.accessibilityLabel=name; [layout save]; }
                if (icon) { b.icon=icon; [b setNeedsDisplay]; }
            }];
        }
        if (changed) [_layout save];
    } else if ([kind isEqual:@"swing"] && fields.count) {
        NSString *what=fields[0];
        double speed=fields.count>1?[fields[1] doubleValue]:_swing.speed;
        if (speed>0) _swing.speed=speed;
        if ([what isEqual:@"off"]) { _swing.active=NO; return; }
        if ([what isEqual:@"on"]) {
            double elapsed=fields.count>2?[fields[2] doubleValue]:0;
            if (!_swing.active) _swing.start=now-elapsed;
            _swing.active=YES;
        } else if ([what isEqual:@"hit"]) {
            _swing.start=now; _swing.lastHit=now; _swing.active=YES;
            [_swing glint];
        }
        [self runClock];
    }
}
- (void)runClock {
    if (_clock) return;
    _clock=[CADisplayLink displayLinkWithTarget:self selector:@selector(clockTick:)];
    [_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)clockTick:(CADisplayLink *)link {
    CFTimeInterval now=CACurrentMediaTime();
    BOOL busy=_swing.active;
    for (AKDuoKey *button in [_left arrayByAddingObjectsFromArray:_right]) {
        if (button.cooldownDuration<=0) continue;
        if (now>=button.cooldownEnd) { [self cool:button remaining:0 duration:0 now:now]; continue; }
        busy=YES; [button setNeedsDisplay];
    }
    [_swing tick];
    if (!busy || self.hidden || !self.window) { [_clock invalidate]; _clock=nil; }
}
- (UIViewController *)presenter {
    UIViewController *vc=self.window.rootViewController;
    while (vc.presentedViewController) vc=vc.presentedViewController;
    return vc;
}
- (void)setEditing:(BOOL)editing {
    _editing=editing;
    [self releaseInputs];
    for (AKDuoKey *button in [_left arrayByAddingObjectsFromArray:_right]) { button.editing=editing; [button setNeedsDisplay]; }
    // Only spells can be changed; the rest step aside until Done.
    for (AKDuoKey *key in @[_target,_jump,_interact,_zoomIn,_zoomOut]) key.hidden=editing;
    _swing.hidden=editing;
    for (AKDuoKey *key in _utility) key.hidden=editing;
    _modes.hidden=editing; _picker.hidden=YES; _editOpen.hidden=YES;
    _editNote.hidden=_editDone.hidden=!editing;
    if (!editing) [_host becomeFirstResponder];
}
- (void)startEditing { [self setEditing:YES]; }
- (void)stopEditing { [self setEditing:NO]; }
- (void)held:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state==UIGestureRecognizerStateBegan && !_editing) {
        [_haptics buttonPressed];
        [self setEditing:YES];
    }
}
- (void)editSlot:(AKDuoKey *)button {
    __weak AKDuoSurface *weakSelf=self;
    __weak AKDuoKey *weakButton=button;
    AKDuoSlotEditor *editor=[[AKDuoSlotEditor alloc] initWithLayout:_layout slot:button.slot icon:button.icon changed:^{
        AKDuoSurface *surface=weakSelf; AKDuoKey *b=weakButton;
        if (!surface || !b) return;
        [surface refreshButton:b];
    }];
    editor.modalPresentationStyle=UIModalPresentationFormSheet;
    editor.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    [self.presenter presentViewController:editor animated:YES completion:nil];
}
- (void)refreshButton:(AKDuoKey *)button {
    AKDuoSlot *slot=button.slot;
    button.key=slot.key;
    button.caption=AKDuoKeyLabel(slot.key);
    button.silver=AKDuoKeyHasModifier(slot.key);
    button.accessibilityLabel=slot.name?:button.caption;
    button.icon=[_layout iconForSlot:slot];
    button.cooldownEnd=0; button.cooldownDuration=0;
    [button setNeedsDisplay];
    if ([slot.art isEqual:@"game"] && slot.action) {
        __weak AKDuoKey *weakButton=button;
        [_layout fetchIconForAction:slot.action completion:^(UIImage *icon, NSString *name) {
            AKDuoKey *b=weakButton;
            if (b && icon && [b.slot.art isEqual:@"game"]) { b.icon=icon; [b setNeedsDisplay]; }
        }];
    }
}
- (AKDuoStick *)stick:(BOOL)vertical {
    AKDuoStick *stick=[AKDuoStick new];
    stick.vertical=vertical;
    stick.sink=_host;
    stick.haptics=_haptics;
    stick.accessibilityIdentifier=vertical?@"duo.move":@"duo.turn";
    [_deck addSubview:stick];
    return stick;
}
- (NSArray *)arc:(NSArray<AKDuoSlot *> *)slots {
    NSMutableArray *result=[NSMutableArray new];
    for (AKDuoSlot *slot in slots) {
        AKDuoKey *button=[self button:slot.slot title:AKDuoKeyLabel(slot.key) symbol:nil];
        button.accessibilityIdentifier=[@"duo." stringByAppendingString:slot.slot];
        button.combat=YES; button.spell=YES; button.slot=slot;
        UILongPressGestureRecognizer *hold=[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
        hold.minimumPressDuration=.8;
        [button addGestureRecognizer:hold];
        [self refreshButton:button];
        [result addObject:button];
    }
    return result;
}
- (void)buildDeck {
    _deck=[AKDuoGround new]; _deck.contentMode=UIViewContentModeRedraw;
    [self addSubview:_deck];
    _modes=[UIButton buttonWithType:UIButtonTypeSystem];
    _modes.accessibilityIdentifier=@"duo.choose";
    _modes.accessibilityLabel=@"Choose controls";
    _modes.tintColor=Ink(0xffdfa3);
    [_modes setImage:[UIImage systemImageNamed:@"chevron.down"] forState:UIControlStateNormal];
    _modes.contentVerticalAlignment=UIControlContentVerticalAlignmentBottom;
    [_modes addTarget:self action:@selector(openModes) forControlEvents:UIControlEventTouchUpInside];
    [_deck addSubview:_modes];
    _picker=[[UISegmentedControl alloc] initWithItems:@[@"Combat",@"Fishing",@"Auctions"]];
    _picker.accessibilityIdentifier=@"duo.picker";
    _picker.backgroundColor=Ink(0x0b1a2a);
    _picker.selectedSegmentTintColor=Ink(0xffdfa3);
    [_picker setTitleTextAttributes:@{NSForegroundColorAttributeName:Ink(0xffdfa3)} forState:UIControlStateNormal];
    [_picker setTitleTextAttributes:@{NSForegroundColorAttributeName:Ink(0x0b1a2a)} forState:UIControlStateSelected];
    [_picker addTarget:self action:@selector(picked:) forControlEvents:UIControlEventValueChanged];
    _picker.hidden=YES;
    [_deck addSubview:_picker];
    _haptics=[AKTouchHaptics new]; _haptics.enabled=YES;
    _walk=[self stick:YES]; _turn=[self stick:NO];
    _swing=[AKDuoSwing new];
    [_deck addSubview:_swing];
    _target=[self button:@"target" title:@"Target" symbol:@"scope"];
    _jump=[self button:@"jump" title:@"Jump" symbol:@"arrow.up"];
    _interact=[self button:@"interact" title:@"Interact" symbol:@"hand.tap.fill"];
    _zoomIn=[self button:@"zoomIn" title:@"Zoom in" symbol:@"plus.magnifyingglass"];
    _zoomOut=[self button:@"zoomOut" title:@"Zoom out" symbol:@"minus.magnifyingglass"];
    _zoomIn.silver=_zoomOut.silver=YES;
    _target.combat=_jump.combat=_interact.combat=_zoomIn.combat=_zoomOut.combat=YES;
    AKDuoKey *trades=[self button:@"trades" title:@"Trades" symbol:@"hammer.fill"];
    NSArray *actions=@[@"cook",@"smelt",@"aid",@"fish",@"book"];
    NSArray *names=@[@"Cooking",@"Smelting",@"First Aid",@"Fishing",@"Spellbook"];
    NSArray *symbols=@[@"fork.knife",@"flame",@"cross.case",@"fish",@"book"];
    NSMutableArray *menu=[NSMutableArray new];
    __weak UIView<AKDuoInput> *host=_host;
    for (NSUInteger i=0;i<names.count;i++) {
        [menu addObject:[UIAction actionWithTitle:names[i] image:[UIImage systemImageNamed:symbols[i]] identifier:nil
            handler:^(UIAction *action) { [host duoAction:actions[i]]; }]];
    }
    trades.menu=[UIMenu menuWithChildren:menu];
    trades.showsMenuAsPrimaryAction=YES;
    _utility=@[[self button:@"esc" title:@"Menu" symbol:@"line.3.horizontal"],
               [self button:@"character" title:@"Character" symbol:@"person.crop.circle"],
               [self button:@"bags" title:@"Bags" symbol:@"bag.fill"],
               trades,[self button:@"map" title:@"Map" symbol:@"map.fill"],
               [self button:@"keyboard" title:@"Keyboard" symbol:@"keyboard"]];
    _left=[self arc:_layout.left];
    _right=[self arc:_layout.right];
    _editOpen=[UIButton buttonWithType:UIButtonTypeSystem];
    _editOpen.accessibilityIdentifier=@"duo.customize";
    _editOpen.accessibilityLabel=@"Customize buttons";
    _editOpen.tintColor=Ink(0xffdfa3);
    [_editOpen setImage:[UIImage systemImageNamed:@"pencil.circle"] forState:UIControlStateNormal];
    [_editOpen addTarget:self action:@selector(startEditing) forControlEvents:UIControlEventTouchUpInside];
    _editOpen.hidden=YES;
    [_deck addSubview:_editOpen];
    _editNote=[UILabel new];
    _editNote.text=@"Tap a spell to change its key or picture";
    _editNote.numberOfLines=2;
    _editNote.adjustsFontSizeToFitWidth=YES;
    _editNote.minimumScaleFactor=.8;
    _editNote.textColor=Ink(0xe1e4eb);
    _editNote.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    _editNote.hidden=YES;
    [_deck addSubview:_editNote];
    _editDone=[UIButton buttonWithType:UIButtonTypeSystem];
    _editDone.accessibilityIdentifier=@"duo.editDone";
    UIButtonConfiguration *done=[UIButtonConfiguration filledButtonConfiguration];
    done.title=@"Done"; done.baseBackgroundColor=Ink(0xffdfa3); done.baseForegroundColor=Ink(0x0b1a2a);
    done.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
    _editDone.configuration=done;
    [_editDone addTarget:self action:@selector(stopEditing) forControlEvents:UIControlEventTouchUpInside];
    _editDone.hidden=YES;
    [_deck addSubview:_editDone];
}
- (instancetype)initWithHost:(UIView<AKDuoInput> *)host folder:(NSString *)folder {
    if ((self=[super initWithFrame:host.frame])) {
        _host=host; _folder=[folder copy];
        _layout=[[AKDuoLayout alloc] initWithFolder:_folder];
        _baseCooldown=[NSMutableDictionary new];
        _linkMode=@"exact";
        AKDuoLinkInstall();
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(linked:) name:AKDuoLinkNotification object:nil];
        self.backgroundColor=UIColor.blackColor;
        [self addSubview:host];
        NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
        [center addObserver:self selector:@selector(inactive:) name:UIApplicationWillResignActiveNotification object:nil];
        [center addObserver:self selector:@selector(inactive:) name:UIWindowDidResignKeyNotification object:nil];
        [center addObserver:self selector:@selector(inactive:) name:UIKeyboardWillShowNotification object:nil];
    }
    return self;
}
- (void)inactive:(NSNotification *)note {
    if ([note.object isKindOfClass:UIWindow.class] && note.object!=self.window) return;
    [self releaseInputs];
}
- (void)releaseInputs {
    [_walk cancelTrackingWithEvent:nil]; [_turn cancelTrackingWithEvent:nil];
    // UIKit may temporarily insert noncontrol views while presenting a menu.
    for (UIView *view in _deck.subviews) {
        if (![view isKindOfClass:AKDuoKey.class]) continue;
        AKDuoKey *button=(AKDuoKey *)view;
        if (!button.menu && button.tracking) [button cancelTrackingWithEvent:nil];
    }
    [_haptics reset];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_monitor invalidate]; _monitor=nil;
    [self releaseInputs];
    if (!self.window) return;
    // A change in posture can leave the outer window bounds unchanged.
    __weak AKDuoSurface *weakSelf=self;
    _monitor=[NSTimer timerWithTimeInterval:.20 repeats:YES block:^(NSTimer *timer) {
        AKDuoSurface *surface=weakSelf;
        if (!surface) { [timer invalidate]; return; }
        if (surface.window.isKeyWindow) [surface updateFold];
    }];
    [NSRunLoop.mainRunLoop addTimer:_monitor forMode:NSRunLoopCommonModes];
}
- (void)layoutSubviews { [super layoutSubviews]; [self updateFold]; }
- (void)updateFold {
#if TARGET_OS_SIMULATOR
    // This fixture supplies its own fold frames, independent of the screen.
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--duo-test"]) return;
#endif
    CGRect fold=CGRectNull;
    if (@available(iOS 27.1,*)) {
        for (UIViewReservedRegion *region in [self reservedRegionsOfKind:UIViewReservedRegionKind.divisionRegionKind]) {
            if (region.active && region.frame.size.width>region.frame.size.height) { fold=region.frame; break; }
        }
    }
#if TARGET_OS_SIMULATOR
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--duo-preview"])
        fold=CGRectMake(0,CGRectGetMidY(self.bounds)-12,self.bounds.size.width,24);
#endif
    [self layoutAroundFold:fold];
}
- (void)openModes {
    [self releaseInputs];
    for (AKDuoKey *key in _utility) key.hidden=YES;
    _modes.hidden=YES;
    _picker.selectedSegmentIndex=UISegmentedControlNoSegment;
    _picker.hidden=NO;
    _editOpen.hidden=_mode!=0;
}
- (void)picked:(UISegmentedControl *)picker { [self selectMode:picker.selectedSegmentIndex]; }
- (void)openFishing { [self selectMode:1]; }
- (void)selectMode:(NSInteger)mode {
    [self releaseInputs];
    _mode=mode; _expanded=NO;
    [self refreshPanels];
}
- (void)toggleExpanded {
    _expanded=!_expanded;
    [self refreshPanels];
}
- (void)refreshPanels {
    if (!_companion && _mode) {
        _companion=[[AKDuoCompanion alloc] initWithFolder:_folder];
        __weak AKDuoSurface *surface=self;
        __weak UIView<AKDuoInput> *host=_host;
        _companion.choose=^(NSInteger mode) { [surface selectMode:mode]; };
        _companion.press=^(NSString *key) { [host duoAction:key]; };
        _companion.expand=^{ [surface toggleExpanded]; };
        [self addSubview:_companion];
    }
    if (_cover && !_coverButton) {
        _coverButton=[UIButton buttonWithType:UIButtonTypeSystem];
        _coverButton.accessibilityIdentifier=@"duo.cover";
        _coverButton.accessibilityLabel=@"Bobber";
        _coverButton.backgroundColor=[Ink(0x102739) colorWithAlphaComponent:.88];
        _coverButton.tintColor=Ink(0xffdfa3);
        _coverButton.layer.cornerRadius=23;
        [_coverButton setImage:[UIImage systemImageNamed:@"fish.fill"] forState:UIControlStateNormal];
        [_coverButton addTarget:self action:@selector(openFishing) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_coverButton];
    }
    _coverButton.frame=CGRectMake(self.bounds.size.width-self.safeAreaInsets.right-58,MAX(12,self.safeAreaInsets.top),46,46);
    _coverButton.hidden=!_cover || _mode;
    _deck.hidden=!_folded || _mode;
    _picker.hidden=YES;
    _editOpen.hidden=YES;
    if (_editing && _mode) [self setEditing:NO];
    _modes.hidden=_editing;
    for (AKDuoKey *key in _utility) key.hidden=_editing;
    _companion.frame=(_cover || _expanded)?self.bounds:_deck.frame;
    [_companion showMode:_mode cover:_cover expanded:_expanded];
    if (!_mode) [_host becomeFirstResponder];
}
- (void)layoutAroundFold:(CGRect)fold {
    CGRect bounds=self.bounds;
    BOOL active=!CGRectIsNull(fold) && fold.size.width>=bounds.size.width*.75 &&
        CGRectGetMinY(fold)>=180 && CGRectGetMaxY(fold)<=bounds.size.height-218 && bounds.size.width>=600;
    // The outer display is short in either orientation. A book posture
    // and the unfolded inner screen both retain the full game.
    CGFloat shortSide=MIN(bounds.size.width,bounds.size.height);
    BOOL cover=!active && shortSide>=320 && shortSide<520 && MAX(bounds.size.width,bounds.size.height)>=600;
    BOOL postureChanged=cover!=_cover || active!=_folded;
    if (postureChanged) {
        _cover=cover; _expanded=NO;
        _mode=cover?1:0;
    }
    CGRect game=bounds;
    if (active) game.size.height=CGRectGetMinY(fold);
    if (postureChanged || !CGRectEqualToRect(_host.frame,game)) [self releaseInputs];
    if (postureChanged) {
        _folded=active;
        if (active && !_deck) [self buildDeck];
        _deck.hidden=!active;
        [_host duoModeChanged:active];
    }
    if (!CGRectEqualToRect(_host.frame,game)) _host.frame=game;
    if (!active) {
        if (postureChanged || (_cover && !CGRectEqualToRect(_companion.frame,bounds))) [self refreshPanels];
        return;
    }
    CGFloat top=CGRectGetMaxY(fold);
    CGRect frame=CGRectMake(0,top,bounds.size.width,bounds.size.height-top);
    UIEdgeInsets safe=self.safeAreaInsets;
    CGFloat w=frame.size.width-2*MAX(safe.left,safe.right);
    CGFloat h=frame.size.height-MAX(5,safe.bottom);
    CGFloat mid=frame.size.width*.5;
    CGFloat header=MIN(66,MAX(48,h*.155));
    CGFloat unit=MIN(w/666,(h-header)/320);
    CGFloat axis=header+(h-header)*.5;
    if (!postureChanged && CGRectEqualToRect(_deck.frame,frame) && _deck.unit==unit && _deck.axisY==axis) return;
    [self releaseInputs];
    _deck.frame=frame; _deck.unit=unit; _deck.header=header; _deck.axisY=axis;
    [_deck setNeedsDisplay];
    _picker.frame=CGRectMake(mid-240,(header-44)/2,480,44);
    _editOpen.frame=CGRectMake(mid+248,(header-44)/2,44,44);
    _editDone.frame=CGRectMake(frame.size.width-MAX(safe.right,16)-96,(header-40)/2,88,40);
    CGFloat noteX=MAX(safe.left,16)+8;
    _editNote.frame=CGRectMake(noteX,0,MAX(80,mid-84-noteX),header);
    _modes.frame=CGRectMake(mid-60,0,120,header+6);
    [self refreshPanels];
    CGFloat step=MIN(82,(w/2-64)/3);
    for (NSInteger i=0;i<6;i++) {
        CGFloat cx=mid+(i<3?-1:1)*(62+step*(.5+(i<3?2-i:i-3)));
        _utility[i].frame=CGRectMake(cx-step*.5,0,step,header);
    }
    for (int sign=-1;sign<=1;sign+=2) {
        CGFloat x=mid+sign*194*unit, radius=73*unit;
        AKDuoStick *stick=sign<0?_walk:_turn;
        stick.frame=CGRectMake(x-radius,axis-radius,2*radius,2*radius);
        NSArray<AKDuoKey *> *arc=sign<0?_left:_right;
        for (NSInteger i=0;i<7;i++) {
            CGFloat a=(-146+37*i)*M_PI/180, side=(i==6 || (i==1 && sign==1)?76:68)*unit;
            CGPoint c=CGPointMake(x-sign*cos(a)*116*unit,axis+sin(a)*116*unit);
            arc[i].frame=CGRectMake(c.x-side/2,c.y-side/2,side,side);
        }
        CGFloat side=72*unit;
        CGPoint c=CGPointMake(x+sign*53*unit,axis+109*unit);
        AKDuoKey *action=sign<0?_target:_jump;
        action.frame=CGRectMake(c.x-side/2,c.y-side/2,side,side);
    }
    CGFloat use=68*unit;
    _zoomIn.frame=CGRectMake(mid-use/2,axis-98*unit-use/2,use,use);
    _zoomOut.frame=CGRectMake(mid-use/2,axis+98*unit-use/2,use,use);
    _interact.frame=CGRectMake(mid-use/2,axis-use/2,use,use);
    CGFloat ring=use+16*unit;
    _swing.frame=CGRectMake(mid-ring/2,axis-ring/2,ring,ring);
}
@end
