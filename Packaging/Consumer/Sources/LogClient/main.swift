import Darwin
import Foundation
import Logging
import ObjCProbe
import OSLog
import PVLogging

let backend = Logging.Logger(label: "PVLoggingConsumer")
backend.info("swift-log remains available")
var evaluations = 0
@MainActor func message() -> String {
    evaluations += 1
    return "swift-message"
}
PVLogPublisher.shared.clearLogs()
let native: os.Logger = PVUnifiedLog.logger(subsystem: "org.provenance.pvlogging.tests", category: "WebDAV")
native.info("private location: \(String("fixture-location"), privacy: .private)")
precondition(PVLogPublisher.shared.getRecentLogs().isEmpty)
PVLogPublisher.shared.setMinLevel(.verbose, forCategory: "general")
DLOG(message())
VLOG(message(), category: .general)
let objcCount = probeObjCLogging()
let entries = PVLogPublisher.shared.getRecentLogs()
#if DEBUG
precondition(evaluations == 2 && objcCount == 3)
precondition(entries.map(\.level) == [.debug, .verbose, .info, .debug, .verbose, .debug])
#else
precondition(evaluations == 0 && objcCount == 1)
precondition(entries.map(\.level) == [.info])
#endif
print("Passed with", evaluations, "Swift and", objcCount, "Objective-C message evaluations")

if let path = ProcessInfo.processInfo.environment["PVLOGGING_FRAMEWORK_CLIENT"] {
    guard let image = dlopen(path, RTLD_NOW),
          let symbol = dlsym(image, "probeFrameworkLogging") else {
        fatalError("Could not load the core-only framework client")
    }
    unsafeBitCast(symbol, to: (@convention(c) () -> Void).self)()
    precondition(PVLogPublisher.shared.getRecentLogs().last?.message == "framework-client")
}
