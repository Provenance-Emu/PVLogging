#import <Foundation/Foundation.h>
#if DEBUG
#define LOGGING_LEVEL_DEBUG 1
#define LOGGING_LEVEL_VERBOSE 1
#endif
@import PVLoggingObjC;
#import <PVLogging/PVLogging.h>
#import <PVLogging/PVLogging-Swift.h>
extern "C" int probeObjCLogging(void) {
    int evaluations = 0;
    ILOG(@"objc-info-%d", ++evaluations);
    DLOG(@"objc-debug-%d", ++evaluations);
    VLOG(@"objc-verbose-%d", ++evaluations);
    PVLog(0, PVLogFlagDebug, __FILE__, __FUNCTION__, __LINE__, @"objc-direct");
#if !DEBUG
    [PVLoggingObjC Dlog:@"release selector" file:@"probe" function:@"probe" line:1];
    [PVLoggingObjC Vlog:@"release selector" file:@"probe" function:@"probe" line:2];
#endif
    return evaluations;
}
