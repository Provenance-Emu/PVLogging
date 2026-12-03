#if canImport(OSLog)
import OSLog

/// OSLog entry points for hosts that own their subsystem and categories.
public enum PVUnifiedLog {
    /// Use the native logger when message interpolation carries privacy or formatting metadata.
    public static func logger(subsystem: String, category: String) -> os.Logger {
        os.Logger(subsystem: subsystem, category: category)
    }

    /// Emit text that the caller has already formatted for public display.
    public static func emitPublic(_ message: String, to log: OSLog, level: OSLogType) {
        os_log("%{public}@", log: log, type: level, message)
    }
}
#endif
