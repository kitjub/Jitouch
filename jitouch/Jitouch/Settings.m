//
//  Settings.m
//  Jitouch
//
//  Copyright 2021 Supasorn Suwajanakorn and Sukolsak Sakshuwong. All rights reserved.
//

#import "Settings.h"
#import <CoreFoundation/CFPreferences.h>
#import <CoreFoundation/CoreFoundation.h>
#import <math.h>

#define kGesture @"Gesture"
#define kCommand @"Command"
#define kIsAction @"IsAction"
#define ModifierFlags @"ModifierFlags"
#define kKeyCode @"KeyCode"
#define kEnable @"Enable"

#define ADD_GESTURE(a, gesture, command) [a addObject:[NSDictionary dictionaryWithObjectsAndKeys:gesture, @"Gesture", command, @"Command", @YES, @"IsAction", @0, @"ModifierFlags", @0, @"KeyCode", [NSNumber numberWithInt:NSOnState], @"Enable", nil]];

NSMutableDictionary *settings;
NSMutableDictionary *trackpadMap;
NSMutableDictionary *magicMouseMap;
NSMutableDictionary *recognitionMap;

//General
float clickSpeed;
float stvt;
int enAll;
int logLevel;

//Trackpad
int enTPAll;
int enHanded;
int nativeThreeFingerDragProtection;

//Magic Mouse
int enMMAll;
int enMMHanded;

//Character Recognition
int enCharRegTP;
int enCharRegMM;
float charRegIndexRingDistance;
int charRegMouseButton;
int enOneDrawing, enTwoDrawing;

NSMutableArray *trackpadCommands;
NSMutableArray *magicMouseCommands;
NSMutableArray *recognitionCommands;

BOOL hasloaded;

BOOL isPrefPane;


@implementation Settings

static int notSynchronize;

+ (NSDictionary *)copyCommandForApplication:(NSString *)application
                             gesture:(NSString *)gesture
                                 commandsKey:(NSString *)commandsKey
                             includeCatchAll:(BOOL)includeCatchAll {
    // Framework-owned surfaces (Quick Look, VisionKit, web/PDF helpers, menu
    // extras) can expose an AX element without a resolvable process name. An
    // unknown app cannot use an app-specific assignment, but it must still be
    // eligible for the user's All Applications gestures.
    if (gesture == nil) return nil;

    @synchronized(self) {
        NSDictionary *map = nil;
        if ([commandsKey isEqualToString:@"TrackpadCommands"]) {
            map = trackpadMap;
        } else if ([commandsKey isEqualToString:@"MagicMouseCommands"]) {
            map = magicMouseMap;
        } else if ([commandsKey isEqualToString:@"RecognitionCommands"]) {
            map = recognitionMap;
        }

        NSDictionary *applicationMap = [map objectForKey:application];
        NSDictionary *command = [applicationMap objectForKey:gesture];
        if (includeCatchAll) {
            if (!command || ![[command objectForKey:@"Enable"] boolValue]) {
                command = [applicationMap objectForKey:@"All Unassigned Gestures"];
            }
            if (!command || ![[command objectForKey:@"Enable"] boolValue]) {
                command = [[map objectForKey:@"All Applications"] objectForKey:gesture];
            }
        } else if (!command) {
            // Preserve the historical special-gesture behavior: a disabled
            // application-specific exact assignment shadows the global exact
            // assignment for commandForGesture().
            command = [[map objectForKey:@"All Applications"] objectForKey:gesture];
        }
        return [command retain];
    }
}

+ (BOOL)isGlobalTrackpadGesture:(NSString *)gesture
              enabledForCommand:(NSString *)command {
    if (gesture == nil || command == nil) return NO;

    NSDictionary *snapshot = [self copyCommandForApplication:@"All Applications"
                                                      gesture:gesture
                                                  commandsKey:@"TrackpadCommands"
                                              includeCatchAll:NO];
    BOOL enabled = [[snapshot objectForKey:@"Enable"] boolValue] &&
                   [[snapshot objectForKey:@"Command"] isEqualToString:command];
    [snapshot release];
    return enabled;
}

+ (void)noteSettingsUpdated2 {
    NSAutoreleasePool *autoreleasepool = [[NSAutoreleasePool alloc] init];
    [[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"My Notification2"
                                                                   object: @"com.jitouch.Jitouch.PrefpaneTarget2"
                                                                 userInfo: @{
     @"enAll": [NSNumber numberWithInt:enAll]
     }
                                                       deliverImmediately: YES];
    [autoreleasepool release];
}


+ (void)setKey:(NSString*)aKey withInt:(int)aValue{
    CFNumberRef value = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &aValue);
    CFPreferencesSetAppValue((CFStringRef)aKey, value, appID);
    CFRelease(value);
    if (!notSynchronize)
        CFPreferencesAppSynchronize(appID);
}

+ (void)setKey:(NSString*)aKey withFloat:(float)aValue{
    CFNumberRef value = CFNumberCreate(kCFAllocatorDefault, kCFNumberFloatType, &aValue);
    CFPreferencesSetAppValue((CFStringRef)aKey, value, appID);
    CFRelease(value);
    if (!notSynchronize)
        CFPreferencesAppSynchronize(appID);
}

+ (void)setKey:(NSString*)aKey with:(id)aValue {
    CFPropertyListRef value = (CFPropertyListRef)aValue;
    CFPreferencesSetAppValue((CFStringRef)aKey, value, appID);
    //CFRelease(value);
    if (!notSynchronize)
        CFPreferencesAppSynchronize(appID);
}

+ (NSArray *)recognitionDefaultCommands {
    NSMutableArray *gestures1 = [[NSMutableArray alloc] init];
    ADD_GESTURE(gestures1, @"B", @"Launch Browser");
    ADD_GESTURE(gestures1, @"F", @"Launch Finder");
    ADD_GESTURE(gestures1, @"N", @"New");
    ADD_GESTURE(gestures1, @"O", @"Open");
    ADD_GESTURE(gestures1, @"S", @"Save");
    ADD_GESTURE(gestures1, @"T", @"New Tab");
    ADD_GESTURE(gestures1, @"Up", @"Copy");
    ADD_GESTURE(gestures1, @"Down", @"Paste");

    ADD_GESTURE(gestures1, @"/ Up", @"Maximize");
    ADD_GESTURE(gestures1, @"Left", @"Maximize Left");
    ADD_GESTURE(gestures1, @"Right", @"Maximize Right");
    ADD_GESTURE(gestures1, @"/ Down", @"Un-Maximize");

    NSDictionary *app1 = [NSDictionary dictionaryWithObjectsAndKeys:@"All Applications", @"Application", @"", @"Path", gestures1, @"Gestures", nil];

    NSMutableArray *apps = [[NSMutableArray alloc] init];
    [apps addObject:app1];

    [gestures1 release];
    return [apps autorelease];
}

+ (void)recognitionDefault {
    [Settings setKey:@"RecognitionCommands" with:[self recognitionDefaultCommands]];
}

+ (NSArray *)trackpadDefaultCommands {
    NSMutableArray *gestures1 = [[NSMutableArray alloc] init];
    ADD_GESTURE(gestures1, @"One-Fix Left-Tap", @"Previous Tab");
    ADD_GESTURE(gestures1, @"One-Fix Right-Tap", @"Next Tab");
    ADD_GESTURE(gestures1, @"One-Fix One-Slide", @"Move / Resize");
    ADD_GESTURE(gestures1, @"One-Fix Two-Slide-Down", @"Close / Close Tab");
    ADD_GESTURE(gestures1, @"One-Fix-Press Two-Slide-Down", @"Quit");
    ADD_GESTURE(gestures1, @"Two-Fix Index-Double-Tap", @"Refresh");
    ADD_GESTURE(gestures1, @"Three-Finger Tap", @"Middle Click");
    ADD_GESTURE(gestures1, @"Pinky-To-Index", @"Zoom");
    ADD_GESTURE(gestures1, @"Index-To-Pinky", @"Minimize");
    //ADD_GESTURE(gestures1, @"Left-Side Scroll", @"Auto Scroll");

    NSDictionary *app1 = [NSDictionary dictionaryWithObjectsAndKeys:@"All Applications", @"Application", @"", @"Path", gestures1, @"Gestures", nil];

    NSMutableArray *apps = [[NSMutableArray alloc] init];
    [apps addObject:app1];

    [gestures1 release];
    return [apps autorelease];
}

+ (void)trackpadDefault {
    [Settings setKey:@"TrackpadCommands" with:[self trackpadDefaultCommands]];
}

+ (NSArray *)magicMouseDefaultCommands {
    NSMutableArray *gestures1 = [[NSMutableArray alloc] init];
    ADD_GESTURE(gestures1, @"Middle-Fix Index-Near-Tap", @"Next Tab");
    ADD_GESTURE(gestures1, @"Middle-Fix Index-Far-Tap", @"Previous Tab");
    ADD_GESTURE(gestures1, @"Middle-Fix Index-Slide-Out", @"Close / Close Tab");
    ADD_GESTURE(gestures1, @"Middle-Fix Index-Slide-In", @"Refresh");
    ADD_GESTURE(gestures1, @"Three-Swipe-Up", @"Show Desktop");
    ADD_GESTURE(gestures1, @"Three-Swipe-Down", @"Mission Control");
    ADD_GESTURE(gestures1, @"V-Shape", @"Move / Resize");
    ADD_GESTURE(gestures1, @"Middle Click", @"Middle Click");

    NSDictionary *app1 = [NSDictionary dictionaryWithObjectsAndKeys:@"All Applications", @"Application", @"", @"Path", gestures1, @"Gestures", nil];

    NSMutableArray *apps = [[NSMutableArray alloc] init];
    [apps addObject:app1];

    [gestures1 release];
    return [apps autorelease];
}

+ (void)magicMouseDefault {
    [Settings setKey:@"MagicMouseCommands" with:[self magicMouseDefaultCommands]];
}

// One source for the historical first-run defaults and missing-key recovery.
+ (NSDictionary *)defaultSettings {
    return @{
        @"enAll": @1, @"ClickSpeed": @0.25f, @"Sensitivity": @4.6666f,
        @"ShowIcon": @1, @"Revision": @(kCurrentRevision), @"LogLevel": @0,
        @"enTPAll": @1, @"Handed": @0, @"NativeThreeFingerDragProtection": @1,
        @"enMMAll": @1, @"MMHanded": @0,
        @"enCharRegTP": @0, @"enCharRegMM": @0, @"charRegMouseButton": @0,
        @"charRegIndexRingDistance": @0.33f, @"enOneDrawing": @0, @"enTwoDrawing": @1,
        @"TrackpadCommands": [self trackpadDefaultCommands],
        @"MagicMouseCommands": [self magicMouseDefaultCommands],
        @"RecognitionCommands": [self recognitionDefaultCommands]
    };
}

+ (NSDictionary *)missingDefaultsForSettings:(NSDictionary *)existing {
    NSMutableDictionary *missing = [NSMutableDictionary dictionary];
    NSDictionary *defaults = [self defaultSettings];
    for (NSString *key in defaults) {
        // A stored NO, zero, empty collection, old revision, or unknown custom
        // key is intentional data, never an invitation to reset preferences.
        if (existing[key] == nil) missing[key] = defaults[key];
    }
    return missing;
}

+ (void)createDefaultPlist {
    // This API historically meant first-run initialization in the engine.
    // Do not overwrite a partial or existing preferences domain.
    [self loadSettings];
}

+ (void)loadSettings2:(NSDictionary*)newSettings {
    if (![newSettings isKindOfClass:[NSDictionary class]])
        return;

    // Normalize the in-memory snapshot as well as cold startup. The legacy
    // notification protocol can carry a domain that predates newer settings.
    NSMutableDictionary *normalized = [[NSMutableDictionary alloc]
        initWithDictionary:[self missingDefaultsForSettings:newSettings]];
    [normalized addEntriesFromDictionary:newSettings];
    [settings release];
    settings = normalized;

    //General
    enAll = [[settings objectForKey:@"enAll"] intValue];
    clickSpeed = [[settings objectForKey:@"ClickSpeed"] floatValue];
    stvt = [[settings objectForKey:@"Sensitivity"] floatValue];
    // Zero/NaN tap duration cannot recognize a tap; do not modify the user's
    // preference on disk or clamp valid custom values.
    if (!isfinite(clickSpeed) || clickSpeed <= 0) clickSpeed = 0.25f;
    if (!isfinite(stvt) || stvt <= 0) stvt = 4.6666f;
    logLevel = [[settings objectForKey:@"LogLevel"] intValue];

    //Trackpad
    enTPAll = [[settings objectForKey:@"enTPAll"] intValue];
    enHanded = [[settings objectForKey:@"Handed"] intValue];
    id nativeDragProtection = [settings objectForKey:@"NativeThreeFingerDragProtection"];
    // Existing installations predate this key. Fail safe: keep macOS native
    // dragging protected until the user explicitly chooses otherwise.
    nativeThreeFingerDragProtection = nativeDragProtection == nil
        ? 1
        : [nativeDragProtection boolValue];

    //Magic Mouse
    enMMAll = [[settings objectForKey:@"enMMAll"] intValue];
    enMMHanded = [[settings objectForKey:@"MMHanded"] intValue];

    //Recognition
    enCharRegTP = [[settings objectForKey:@"enCharRegTP"] intValue];
    enCharRegMM = [[settings objectForKey:@"enCharRegMM"] intValue];
    enOneDrawing = [[settings objectForKey:@"enOneDrawing"] intValue];
    enTwoDrawing = [[settings objectForKey:@"enTwoDrawing"] intValue];

    if (![settings objectForKey:@"charRegIndexRingDistance"])
        charRegIndexRingDistance = 0.3;
    else
        charRegIndexRingDistance = [[settings objectForKey:@"charRegIndexRingDistance"] floatValue];

    if (![settings objectForKey:@"charRegMouseButton"])
        charRegMouseButton = 0;
    else
        charRegMouseButton = [[settings objectForKey:@"charRegMouseButton"] intValue];


    trackpadCommands = [settings objectForKey:@"TrackpadCommands"];
    magicMouseCommands = [settings objectForKey:@"MagicMouseCommands"];
    recognitionCommands = [settings objectForKey:@"RecognitionCommands"];


    void (^optimize)(NSArray*, NSMutableDictionary*) = ^(NSArray *commands, NSMutableDictionary *map) {
        for (NSDictionary *app in commands) {
            NSString *appName = [app objectForKey:@"Application"];
            if (!isPrefPane) {
                if ([appName isEqualToString:@"Chrome"])
                    appName = @"Google Chrome";
                else if ([appName isEqualToString:@"Word"])
                    appName = @"Microsoft Word";
            }

            NSMutableDictionary *gestures = [[NSMutableDictionary alloc] init];
            for (NSDictionary *gesture in [app objectForKey:@"Gestures"]) {
                [gestures setObject:gesture forKey:[gesture objectForKey:@"Gesture"]];
            }
            [map setObject:gestures forKey:appName];
            [gestures release];
        }
    };

    // Build complete immutable-enough snapshots before swapping them into the
    // live engine. Gesture callbacks can continue reading the previous maps
    // until the synchronized swap completes.
    NSMutableDictionary *newTrackpadMap = [[NSMutableDictionary alloc] init];
    NSMutableDictionary *newMagicMouseMap = [[NSMutableDictionary alloc] init];
    NSMutableDictionary *newRecognitionMap = [[NSMutableDictionary alloc] init];
    optimize(trackpadCommands, newTrackpadMap);
    optimize(magicMouseCommands, newMagicMouseMap);
    optimize(recognitionCommands, newRecognitionMap);

    @synchronized(self) {
        [trackpadMap release];
        trackpadMap = newTrackpadMap;
        [magicMouseMap release];
        magicMouseMap = newMagicMouseMap;
        [recognitionMap release];
        recognitionMap = newRecognitionMap;
    }
}

// Use exactly the same CFPreferences domain as JTSettingsStore. Reading the
// backing plist directly bypasses cfprefsd and can see a stale, missing, or
// partial file even when the modern UI shows its defaults as enabled.
+ (void)loadSettingsFromPreferencesDomain:(NSString *)domain {
    CFStringRef preferencesID = (CFStringRef)domain;
    BOOL synchronized = CFPreferencesSynchronize(preferencesID,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFDictionaryRef values = CFPreferencesCopyMultiple(NULL, preferencesID,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSDictionary *existing = (NSDictionary *)values ?: @{};
    NSDictionary *missing = [self missingDefaultsForSettings:existing];
    // Backfill only absent keys (including defaults for a clean installation).
    // Do not write if the initial synchronization failed.
    if (synchronized && [missing count] != 0) {
        CFPreferencesSetMultiple((CFDictionaryRef)missing, NULL, preferencesID,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (!CFPreferencesSynchronize(preferencesID,
                kCFPreferencesCurrentUser, kCFPreferencesAnyHost))
            NSLog(@"Jitouch could not synchronize missing preference defaults.");
    }
    // Load the merged snapshot immediately: no disk round trip, no race with
    // creation of the physical plist, and no zero-initialized engine flags.
    [self loadSettings2:existing];
    if (values != NULL) CFRelease(values);
}

+ (void)loadSettings {
    [self loadSettingsFromPreferencesDomain:(NSString *)appID];
}

+ (void)loadSettings:(id)sender {
    @synchronized(sender) {
        if (hasloaded)
            return;
        [Settings loadSettings];
        hasloaded = YES;
    }
}

@end
