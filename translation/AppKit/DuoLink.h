#import <Foundation/Foundation.h>

// Messages from the PaladinDuo addon to the Duo controller. The addon passes
// them through the game's own text to speech call, which this file catches
// before anything is spoken. Only text starting with the link prefix is
// caught; real text to speech still plays. Nothing reads game memory.
extern NSNotificationName const AKDuoLinkNotification;
extern NSString *const AKDuoLinkPrefix;

// Parses one link message and posts AKDuoLinkNotification on the main thread.
// userInfo: @"kind" (cd, gcd, slot, swing, mode) and @"fields" (array of strings).
// Returns NO for text that is not a link message.
BOOL AKDuoLinkReceive(NSString *text);

// Installs the text to speech hook once. Safe to call repeatedly.
void AKDuoLinkInstall(void);
