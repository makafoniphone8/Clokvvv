#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#define DOM @"com.user.clockcraft"
#define FROST_TAG 0xC10C

static BOOL gEnabled = YES;
static NSInteger gPreset = 0, gColor = 0;
static CGFloat gSX = 1, gSY = 1, gTint = 0.25;

static void loadPrefs(void) {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:DOM];
    id v;
    gEnabled = (v = [d objectForKey:@"enabled"]) ? [v boolValue] : YES;
    gPreset  = (v = [d objectForKey:@"preset"])  ? [v integerValue] : 0;
    gColor   = (v = [d objectForKey:@"color"])   ? [v integerValue] : 0;
    gTint    = (v = [d objectForKey:@"tintAlpha"]) ? [v doubleValue] : 0.25;
    CGFloat cx = (v = [d objectForKey:@"scaleX"]) ? [v doubleValue] : 1;
    CGFloat cy = (v = [d objectForKey:@"scaleY"]) ? [v doubleValue] : 1;
    switch (gPreset) {               // растяжение по вертикали
        case 1: gSX = 1; gSY = 1.2; break;   // чуть вытянутые
        case 2: gSX = 1; gSY = 1.5; break;   // наполовину
        case 3: gSX = 1; gSY = 1.9; break;   // полностью
        case 4: gSX = cx; gSY = cy; break;   // слайдеры
        default: gSX = 1; gSY = 1;
    }
}

static UIColor *tintColor(void) {
    switch (gColor) {
        case 1: return UIColor.blackColor;
        case 2: return [UIColor systemBlueColor];
        case 3: return [UIColor systemPinkColor];
        case 4: return [UIColor systemGreenColor];
        case 5: return [UIColor systemOrangeColor];
        default: return UIColor.whiteColor;
    }
}

static UILabel *findTimeLabel(UIView *root) {
    // 1) по ivar, 2) запасной вариант: самый большой UILabel с цифрами
    Ivar iv = class_getInstanceVariable([root class], "_timeLabel");
    id obj = iv ? object_getIvar(root, iv) : nil;
    if ([obj isKindOfClass:UILabel.class]) return obj;
    UILabel *best = nil;
    NSMutableArray *q = [NSMutableArray arrayWithObject:root];
    while (q.count) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if ([v isKindOfClass:UILabel.class]) {
            UILabel *l = (UILabel *)v;
            if (l.tag != FROST_TAG && l.font.pointSize > best.font.pointSize) best = l;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return best;
}

static void applyFrost(UIView *dateView) {
    UILabel *time = findTimeLabel(dateView);
    if (!time || !time.superview) return;
    UIView *host = time.superview;
    UIVisualEffectView *frost = [host viewWithTag:FROST_TAG];

    if (!gEnabled) {                       // выключено — вернуть оригинал
        [frost removeFromSuperview];
        time.hidden = NO;
        return;
    }
    if (!frost) {
        frost = [[UIVisualEffectView alloc] initWithEffect:
                 [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
        frost.tag = FROST_TAG;
        frost.userInteractionEnabled = NO;
        UIView *tint = [UIView new]; tint.tag = FROST_TAG + 1;
        [frost.contentView addSubview:tint];
        UILabel *mask = [UILabel new]; mask.tag = FROST_TAG;
        frost.maskView = mask;
        [host insertSubview:frost belowSubview:time];
    }
    UILabel *mask = (UILabel *)frost.maskView;
    mask.text = time.text;
    mask.font = time.font;
    mask.textAlignment = time.textAlignment;
    mask.textColor = UIColor.blackColor;   // маска: важна только альфа

    // сбрасываем transform перед пересчётом frame
    frost.transform = CGAffineTransformIdentity;
    frost.frame = time.frame;
    mask.frame = frost.bounds;
    UIView *tint = [frost.contentView viewWithTag:FROST_TAG + 1];
    tint.frame = frost.bounds;
    tint.backgroundColor = [tintColor() colorWithAlphaComponent:gTint];

    // растяжение: якорь сверху по центру
    CGFloat h = frost.bounds.size.height;
    frost.transform = CGAffineTransformTranslate(
        CGAffineTransformMakeScale(gSX, gSY), 0, (gSY - 1) * h / 2 / gSY);

    time.hidden = YES;                      // оригинал прячем, SpringBoard его не трогает дальше
}

%hook SBFLockScreenDateView
- (void)layoutSubviews {
    %orig;
    applyFrost((UIView *)self);
}
%end

static void reload(CFNotificationCenterRef c, void *o, CFStringRef n, const void *x, CFDictionaryRef i) {
    loadPrefs();
    dispatch_async(dispatch_get_main_queue(), ^{
        for (UIWindow *w in UIApplication.sharedApplication.windows)
            [w setNeedsLayout], [w layoutIfNeeded];
    });
}

%ctor {
    loadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, reload,
        CFSTR("com.user.clockcraft/reload"), NULL, CFNotificationSuspensionBehaviorCoalesce);
}
