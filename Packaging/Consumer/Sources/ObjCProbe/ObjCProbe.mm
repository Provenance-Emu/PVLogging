#import <Foundation/Foundation.h>
#if DEBUG
#define LOGGING_LEVEL_DEBUG 1
#define LOGGING_LEVEL_VERBOSE 1
#endif
@import PVLoggingObjC;
#import <PVLogging/PVLogging.h>
extern "C" int probeObjCLogging(void) {
    int evaluations = 0;
    ILOG(@"objc-info-%d", ++evaluations);
    DLOG(@"objc-debug-%d", ++evaluations);
    VLOG(@"objc-verbose-%d", ++evaluations);
    return evaluations;
}
