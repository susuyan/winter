import Foundation
import os.log

/// 统一日志系统，支持可配置的日志级别
struct Logger {
    enum Level: Int, Comparable {
        case debug = 0
        case info = 1
        case warning = 2
        case error = 3

        static func < (lhs: Level, rhs: Level) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    private static let subsystem = "com.winter.slashmenu"
    private static var currentLevel: Level = {
        #if DEBUG
        return .debug
        #else
        return .info
        #endif
    }()

    static func setLevel(_ level: Level) {
        currentLevel = level
    }

    static func debug(_ message: String, category: String = "General") {
        log(.debug, message, category: category)
    }

    static func info(_ message: String, category: String = "General") {
        log(.info, message, category: category)
    }

    static func warning(_ message: String, category: String = "General") {
        log(.warning, message, category: category)
    }

    static func error(_ message: String, category: String = "General") {
        log(.error, message, category: category)
    }

    private static func log(_ level: Level, _ message: String, category: String) {
        guard level >= currentLevel else { return }

        let logger = OSLog(subsystem: subsystem, category: category)
        let prefix: String

        switch level {
        case .debug: prefix = "DEBUG"
        case .info: prefix = "INFO"
        case .warning: prefix = "WARNING"
        case .error: prefix = "ERROR"
        }

        os_log("%{public}@: %{public}@", log: logger, type: .debug, prefix, message)
    }
}

// MARK: - Category Extensions
extension Logger {
    static let accessibility = "Accessibility"
    static let windowTracker = "WindowTracker"
    static let textDetector = "TextDetector"
    static let caret = "Caret"
    static let menu = "Menu"
}
