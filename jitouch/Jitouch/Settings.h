//
//  Settings.h
//  Jitouch
//
//  Copyright 2021 Supasorn Suwajanakorn and Sukolsak Sakshuwong. All rights reserved.
//

#import <Cocoa/Cocoa.h>

#define kCurrentRevision 26
#define kAcceptableOldestRevision 13
#define appID CFSTR("com.jitouch.Jitouch")

extern NSMutableDictionary *settings;
extern NSMutableDictionary *trackpadMap;
extern NSMutableDictionary *magicMouseMap;
extern NSMutableDictionary *recognitionMap;

//General
extern float clickSpeed;
extern float stvt;
extern int enAll;
extern int logLevel;
typedef enum log_level_t : int {
    LOG_LEVEL_ERROR = -1,
    LOG_LEVEL_DEFAULT = 0,
    LOG_LEVEL_INFO = 1,
    LOG_LEVEL_DEBUG = 2,
    LOG_LEVEL_TRACE = 3,
} log_level_t;

//Trackpad
extern int enTPAll;
extern int enHanded;
extern int nativeThreeFingerDragProtection;

//Magic Mouse
extern int enMMAll;
extern int enMMHanded;

//Character Recognition
extern int enCharRegTP;
extern int enCharRegMM;
extern float charRegIndexRingDistance;
extern int charRegMouseButton;
extern int enOneDrawing, enTwoDrawing;

extern NSMutableArray *trackpadCommands;
extern NSMutableArray *magicMouseCommands;
extern NSMutableArray *recognitionCommands;

extern BOOL hasloaded;

extern BOOL isPrefPane;


@interface Settings : NSObject

+ (void)loadSettings;
// Same production load path; an isolated domain is usable in regression tests.
+ (void)loadSettingsFromPreferencesDomain:(NSString *)domain;
//+ (void)noteSettingsUpdated;
+ (void)noteSettingsUpdated2;
+ (void)setKey:(NSString*)aKey withInt:(int)aValue;
//+ (void)setKey:(NSString*)aKey withFloat:(float)aValue;
+ (void)setKey:(NSString*)aKey with:(id)aValue;
+ (void)trackpadDefault;
+ (void)magicMouseDefault;
+ (void)recognitionDefault;
+ (void)createDefaultPlist;
+ (void)loadSettings:(id)sender;
+ (void)loadSettings2:(NSDictionary*)newSettings;

/// Returns a retained command snapshot. The caller must release it. Lookups
/// and map replacement share the same lock so live editor updates cannot free
/// a command while a gesture thread is using it.
+ (NSDictionary *)copyCommandForApplication:(NSString *)application
                                     gesture:(NSString *)gesture
                                 commandsKey:(NSString *)commandsKey
                             includeCatchAll:(BOOL)includeCatchAll;

/// Fast path for system-level trackpad controls. Unlike normal gesture
/// routing, this reads only the All Applications map and never asks
/// Accessibility which application is under the pointer.
+ (BOOL)isGlobalTrackpadGesture:(NSString *)gesture
              enabledForCommand:(NSString *)command;

@end
