#import "DuoLink.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import <QuartzCore/QuartzCore.h>

NSNotificationName const AKDuoLinkNotification=@"AKDuoLinkNotification";
NSString *const AKDuoLinkPrefix=@"wkduo1|";

BOOL AKDuoLinkReceive(NSString *text) {
    if (![text isKindOfClass:NSString.class] || ![text hasPrefix:AKDuoLinkPrefix]) return NO;
    NSArray<NSString *> *parts=[[text substringFromIndex:AKDuoLinkPrefix.length] componentsSeparatedByString:@"|"];
    if (!parts.count || !parts[0].length) return YES;
    NSDictionary *info=@{@"kind":parts[0],@"fields":[parts subarrayWithRange:NSMakeRange(1,parts.count-1)],
                         @"time":@(CACurrentMediaTime())};
    void (^post)(void)=^{ [NSNotificationCenter.defaultCenter postNotificationName:AKDuoLinkNotification object:nil userInfo:info]; };
    if (NSThread.isMainThread) post(); else dispatch_async(dispatch_get_main_queue(),post);
    return YES;
}

static void (*realSpeak)(id,SEL,AVSpeechUtterance *);
static void LinkSpeak(AVSpeechSynthesizer *synth, SEL cmd, AVSpeechUtterance *utterance) {
    if (!AKDuoLinkReceive(utterance.speechString)) { realSpeak(synth,cmd,utterance); return; }
    // Finish the swallowed utterance the way a spoken one would, so the
    // game's speech queue keeps moving.
    id<AVSpeechSynthesizerDelegate> delegate=synth.delegate;
    dispatch_async(dispatch_get_main_queue(),^{
        if ([delegate respondsToSelector:@selector(speechSynthesizer:didStartSpeechUtterance:)])
            [delegate speechSynthesizer:synth didStartSpeechUtterance:utterance];
        if ([delegate respondsToSelector:@selector(speechSynthesizer:didFinishSpeechUtterance:)])
            [delegate speechSynthesizer:synth didFinishSpeechUtterance:utterance];
    });
}

void AKDuoLinkInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once,^{
        Method method=class_getInstanceMethod(AVSpeechSynthesizer.class,@selector(speakUtterance:));
        if (!method) return;
        realSpeak=(void (*)(id,SEL,AVSpeechUtterance *))method_setImplementation(method,(IMP)LinkSpeak);
    });
}
