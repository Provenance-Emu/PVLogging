#if canImport(OSLog)
import OSLog

/// Emits preformatted public text using the caller's subsystem, category and severity.
public enum PVUnifiedLog {
    public static func emitPublic(_ message: String, to log: OSLog, level: OSLogType) {
        os_log("%{public}@", log: log, type: level, message)
    }
}
#endif
