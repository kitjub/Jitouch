#import <Cocoa/Cocoa.h>
#import <CoreFoundation/CFPreferences.h>
#import <math.h>

#import "Settings.h"

static NSUInteger assertions;

static void Assert(BOOL condition, NSString *message) {
    assertions++;
    if (!condition) {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

static NSDictionary *CommandWithGesture(NSString *gesture, NSString *name,
                                        BOOL enabled) {
    return @{ @"Gesture": gesture, @"Command": name, @"IsAction": @YES,
              @"ModifierFlags": @0, @"KeyCode": @0,
              @"Enable": @(enabled) };
}

static NSDictionary *Command(NSString *name) {
    return CommandWithGesture(@"Tap", name, YES);
}

static NSDictionary *SettingsFixture(NSString *name, NSNumber *nativeDragProtection) {
    NSDictionary *application = @{ @"Application": @"All Applications", @"Path": @"",
                                    @"Gestures": @[Command(name)] };
    NSMutableDictionary *fixture = [@{
        @"enAll": @1, @"ClickSpeed": @0.25, @"Sensitivity": @4,
        @"LogLevel": @0, @"enTPAll": @1, @"Handed": @0,
        @"enMMAll": @0, @"MMHanded": @0, @"enCharRegTP": @0,
        @"enCharRegMM": @0, @"enOneDrawing": @0, @"enTwoDrawing": @1,
        @"TrackpadCommands": @[application], @"MagicMouseCommands": @[],
        @"RecognitionCommands": @[]
    } mutableCopy];
    if (nativeDragProtection != nil) {
        fixture[@"NativeThreeFingerDragProtection"] = nativeDragProtection;
    }
    return fixture;
}

// Exercise the exact production CFPreferences startup path using unique,
// isolated domains. Never touch com.jitouch.Jitouch or the user's settings.
static NSDictionary *ReadDomain(NSString *domain) {
    CFDictionaryRef values = CFPreferencesCopyMultiple(NULL, (CFStringRef)domain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return [(NSDictionary *)values autorelease];
}

static void ClearDomain(NSString *domain) {
    NSArray *keys = [ReadDomain(domain) allKeys];
    if (keys.count > 0) {
        CFPreferencesSetMultiple(NULL, (CFArrayRef)keys, (CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize((CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
}

static void TestPreferencesStartup(void) {
    NSString *domain = [@"com.jitouch.EngineSettingsTests." stringByAppendingString:
        [[NSUUID UUID] UUIDString]];
    @try {
        // Clean install: engine flags and command map are ready immediately,
        // also persisted for the UI through the very same preferences domain.
        [Settings loadSettingsFromPreferencesDomain:domain];
        Assert(enAll == 1 && enTPAll == 1, @"clean startup opens recognition gate");
        Assert(fabsf(clickSpeed - 0.25f) < 0.0001f &&
               fabsf(stvt - 4.6666f) < 0.0001f, @"historical default thresholds loaded");
        Assert([Settings isGlobalTrackpadGesture:@"One-Fix Left-Tap"
                               enabledForCommand:@"Previous Tab"], @"default One-Fix assignment available");
        NSDictionary *fresh = ReadDomain(domain);
        Assert([fresh[@"enAll"] intValue] == 1 && [fresh[@"enTPAll"] intValue] == 1 &&
               [fresh[@"TrackpadCommands"] count] == 1, @"defaults accessible from CFPreferences");

        // Reproduce the reported symptom: a nonempty, partial preferences
        // domain suppresses first-run initialization in the old implementation.
        ClearDomain(domain);
        NSDictionary *partial = @{@"ShowIcon": @1, @"UnknownLegacyKey": @"keep",
            @"TrackpadCommands": SettingsFixture(@"Custom", @YES)[@"TrackpadCommands"],
            @"MagicMouseCommands": @[], @"Revision": @13};
        CFPreferencesSetMultiple((CFDictionaryRef)partial, NULL, (CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        Assert(CFPreferencesSynchronize((CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost), @"partial fixture synchronized");
        [Settings loadSettingsFromPreferencesDomain:domain];
        Assert(enAll == 1 && enTPAll == 1 && clickSpeed > 0 && stvt > 0,
               @"partial domain no longer leaves recognition flags and thresholds at zero");
        Assert([Settings isGlobalTrackpadGesture:@"Tap" enabledForCommand:@"Custom"],
               @"existing custom gesture preserved");
        NSDictionary *repaired = ReadDomain(domain);
        for (NSString *key in partial) {
            Assert([partial[key] isEqual:repaired[key]], @"existing value is untouched on disk");
        }
        Assert([repaired[@"RecognitionCommands"] count] == 1, @"only missing collection backfilled");

        // Explicit off, an intentionally empty array, and custom thresholds
        // are authoritative; recovery cannot overwrite them.
        NSDictionary *disabled = @{@"enAll": @0, @"enTPAll": @0,
            @"ClickSpeed": @0.31f, @"Sensitivity": @7.0f,
            @"TrackpadCommands": @[], @"NativeThreeFingerDragProtection": @0};
        CFPreferencesSetMultiple((CFDictionaryRef)disabled, NULL, (CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        Assert(CFPreferencesSynchronize((CFStringRef)domain,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost), @"disabled fixture synchronized");
        [Settings loadSettingsFromPreferencesDomain:domain];
        Assert(enAll == 0 && enTPAll == 0, @"explicitly disabled gestures remain disabled");
        Assert(fabsf(clickSpeed - 0.31f) < 0.0001f && stvt == 7.0f,
               @"custom thresholds retained");
        Assert(trackpadMap.count == 0 && nativeThreeFingerDragProtection == 0,
               @"intentional empty map and explicit drag preference retained");
        NSDictionary *saved = ReadDomain(domain);
        for (NSString *key in disabled) {
            Assert([disabled[key] isEqual:saved[key]], @"explicit configuration remains untouched on disk");
        }

        // Legacy notifications may contain fewer keys than the modern UI.
        [Settings loadSettings2:@{@"enAll": @0, @"TrackpadCommands": @[]}];
        Assert(enAll == 0 && enTPAll == 1 && clickSpeed > 0 && stvt > 0 &&
               trackpadMap.count == 0, @"partial legacy snapshot uses defaults without overriding off or empty");
        [Settings loadSettings2:@{@"ClickSpeed": @0, @"Sensitivity": @0}];
        Assert(clickSpeed > 0 && stvt > 0, @"invalid zero thresholds cannot silently disable tap recognition");
    } @finally {
        ClearDomain(domain);
    }
}

int main(void) {
    @autoreleasepool {
        TestPreferencesStartup();
        NSDictionary *first = SettingsFixture(@"First", @YES);
        NSDictionary *second = SettingsFixture(@"Second", @NO);
        [Settings loadSettings2:first];
        Assert(nativeThreeFingerDragProtection == 1,
               @"native drag protection loads enabled");
        [Settings loadSettings2:second];
        Assert(nativeThreeFingerDragProtection == 0,
               @"native drag protection reloads disabled");
        [Settings loadSettings2:SettingsFixture(@"Legacy", nil)];
        Assert(nativeThreeFingerDragProtection == 1,
               @"legacy settings fail safe to native drag protection");
        [Settings loadSettings2:first];

        NSDictionary *snapshot = [Settings copyCommandForApplication:@"Safari"
                                                               gesture:@"Tap"
                                                           commandsKey:@"TrackpadCommands"
                                                       includeCatchAll:YES];
        Assert([[snapshot objectForKey:@"Command"] isEqualToString:@"First"], @"initial snapshot lookup");
        [snapshot release];

        snapshot = [Settings copyCommandForApplication:nil
                                                gesture:@"Tap"
                                            commandsKey:@"TrackpadCommands"
                                        includeCatchAll:YES];
        Assert([[snapshot objectForKey:@"Command"] isEqualToString:@"First"],
               @"anonymous framework surfaces use All Applications fallback");
        [snapshot release];

        snapshot = [Settings copyCommandForApplication:nil
                                                gesture:@"Tap"
                                            commandsKey:@"TrackpadCommands"
                                        includeCatchAll:NO];
        Assert([[snapshot objectForKey:@"Command"] isEqualToString:@"First"],
               @"anonymous surfaces retain global special-gesture lookup");
        [snapshot release];

        NSDictionary *globalEdge = @{
            @"Application": @"All Applications", @"Path": @"",
            @"Gestures": @[CommandWithGesture(@"Left-Side Volume Scrub",
                                               @"Volume Scrub", YES)]
        };
        NSDictionary *appEdge = @{
            @"Application": @"KakaoTalk", @"Path": @"/Applications/KakaoTalk.app",
            @"Gestures": @[CommandWithGesture(@"Right-Side Volume Scrub",
                                               @"Volume Scrub", YES)]
        };
        NSMutableDictionary *edgeFixture = [SettingsFixture(@"Other", @YES) mutableCopy];
        edgeFixture[@"TrackpadCommands"] = @[globalEdge, appEdge];
        [Settings loadSettings2:edgeFixture];
        Assert([Settings isGlobalTrackpadGesture:@"Left-Side Volume Scrub"
                               enabledForCommand:@"Volume Scrub"],
               @"global system gesture uses its enabled exact command");
        Assert(![Settings isGlobalTrackpadGesture:@"Left-Side Volume Scrub"
                                enabledForCommand:@"Other"],
               @"global system gesture requires the expected command");
        Assert(![Settings isGlobalTrackpadGesture:@"Right-Side Volume Scrub"
                                enabledForCommand:@"Volume Scrub"],
               @"an app-specific mapping cannot enter the global hardware path");
        edgeFixture[@"TrackpadCommands"] = @[@{
            @"Application": @"All Applications", @"Path": @"",
            @"Gestures": @[CommandWithGesture(@"Left-Side Volume Scrub",
                                               @"Volume Scrub", NO)]
        }];
        [Settings loadSettings2:edgeFixture];
        Assert(![Settings isGlobalTrackpadGesture:@"Left-Side Volume Scrub"
                                enabledForCommand:@"Volume Scrub"],
               @"a disabled global system gesture remains inactive");
        [edgeFixture release];
        [Settings loadSettings2:first];

        __block int failures = 0;
        dispatch_group_t group = dispatch_group_create();
        dispatch_queue_t queue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
        dispatch_group_async(group, queue, ^{
            for (NSUInteger index = 0; index < 2000; index++) {
                [Settings loadSettings2:(index & 1) ? first : second];
            }
        });
        for (NSUInteger reader = 0; reader < 4; reader++) {
            dispatch_group_async(group, queue, ^{
                for (NSUInteger index = 0; index < 10000; index++) {
                    NSDictionary *command = [Settings copyCommandForApplication:@"Safari"
                                                                         gesture:@"Tap"
                                                                     commandsKey:@"TrackpadCommands"
                                                                 includeCatchAll:YES];
                    NSString *name = [command objectForKey:@"Command"];
                    if (![name isEqualToString:@"First"] && ![name isEqualToString:@"Second"]) {
                        __sync_fetch_and_add(&failures, 1);
                    }
                    [command release];
                }
            });
        }
        dispatch_group_wait(group, DISPATCH_TIME_FOREVER);
        dispatch_release(group);
        Assert(failures == 0, @"concurrent live-map reload and retained lookup");
        NSLog(@"PASS: %lu engine-settings assertions", (unsigned long)assertions);
    }
    return 0;
}
