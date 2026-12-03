//#import <CocoaLumberjack/DDLog.h>
#if PVLOGGING_FRAMEWORK_BUILD
#import <PVLogging/PVLogging-Swift.h>
#else
@import PVLogging;
#endif
#import <Foundation/Foundation.h>
#import "PVLoggingObjC.h"

#undef ELOG
#undef WLOG
#undef ILOG
#undef VLOG
#undef DLOG

static void writeLog(NSUInteger flag, const char *file, const char *function,
                     int line, NSString *formattedMessage, BOOL clientDebugEnabled) {
    // Convert C strings to NSString
    NSString *fileString = file ? [NSString stringWithUTF8String:file] : @"";
    NSString *functionString = function ? [NSString stringWithUTF8String:function] : @"";
    
    if ((flag == PVLogFlagDebug || flag == PVLogFlagVerbose) && !clientDebugEnabled) {
        return;
    }
    // Create log entry
    PVLogEntry* logEntry = [[PVLogEntry alloc] initWithMessage:formattedMessage];
    [PVLogging.sharedInstance add:logEntry];
    
    // Call the appropriate Swift logging method based on log level
    switch (flag) {
        case PVLogFlagVerbose:
        case PVLogFlagDebug:
            [PVLoggingObjC emitEnabledDebugMessage:formattedMessage verbose:flag == PVLogFlagVerbose
                                             file:fileString function:functionString line:line];
            break;

        case PVLogFlagInfo:
            [PVLoggingObjC Ilog:formattedMessage file:fileString function:functionString line:line];
            break;
            
        case PVLogFlagWarning:
            [PVLoggingObjC Wlog:formattedMessage file:fileString function:functionString line:line];
            break;
            
        case PVLogFlagError:
            [PVLoggingObjC Elog:formattedMessage file:fileString function:functionString line:line];
            break;
            
        default:
            // Default to debug log if level is unknown
            [PVLoggingObjC Dlog:formattedMessage file:fileString function:functionString line:line];
            break;
    }
}

void PVLogFromClient(BOOL debugEnabled, NSUInteger level, NSUInteger flag, const char *file,
                     const char *function, int line, NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    writeLog(flag, file, function, line, message, debugEnabled);
}

// Preserve the C symbol for clients compiled with the original header.
#undef PVLog
void PVLog(NSUInteger level, NSUInteger flag, const char *file, const char *function,
           int line, NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
#if DEBUG
    writeLog(flag, file, function, line, message, YES);
#else
    writeLog(flag, file, function, line, message, NO);
#endif
}

// ClassFinder.m
#import <objc/runtime.h>

@implementation ClassFinderObjC

+ (NSArray<Class> * _Nonnull)findSubclassesOf:(Class _Nonnull)parentClass {
    NSMutableArray<Class> *result = [NSMutableArray array];
    unsigned int count = 0;
    Class *classes = NULL;
    
    @try {
        classes = objc_copyClassList(&count);
        for (unsigned int i = 0; i < count; i++) {
            Class superClass = class_getSuperclass(classes[i]);
            if (superClass == parentClass) {
                [result addObject:classes[i]];
            }
        }
    } @finally {
        if (classes) {
            free(classes);
        }
    }
    
    return [result copy];
}

@end
