//
//  AppDecryptProgressViewController.h
//  Cyanide
//
//  Sheet shown while App Decrypt works: the steps, the current file, how far
//  it is and for how long, then the result.
//

#import <UIKit/UIKit.h>
#import "tweaks/app_decrypt.h"

@interface AppDecryptProgressViewController : UIViewController

- (instancetype)initWithAppName:(NSString *)name icon:(UIImage *)icon;

// Main queue only. `fraction` counts from AppDecryptPhaseDecrypt on.
- (void)showPhase:(AppDecryptPhase)phase detail:(NSString *)detail fraction:(double)fraction;

// Ends the progress. onShare gets the view to point the share sheet at.
- (void)finishWithMessage:(NSString *)message onShare:(void (^)(UIViewController *presenter, UIView *source))onShare;
- (void)failWithMessage:(NSString *)message;

@end
