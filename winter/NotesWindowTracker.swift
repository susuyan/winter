import Foundation
import AppKit


/// 跟踪 Notes 应用的窗口位置和状态
final class NotesWindowTracker {
    // MARK: - Types

    struct WindowFrame: Equatable {
        let position: CGPoint  // Top-left corner
        let size: CGSize

        var bottomRight: CGPoint {
            CGPoint(x: position.x + size.width, y: position.y + size.height)
        }
    }

    // MARK: - Properties

    static let shared = NotesWindowTracker()

    var onWindowFrameChanged: ((WindowFrame?) -> Void)?

    private var application: Application?
    private var observer: Observer?
    private var currentFrame: WindowFrame?

    // MARK: - Lifecycle

    private init() {}

    // MARK: - Public Methods

    func startTracking() {
        guard AccessibilityManager.shared.isTrusted else {
            Logger.warning("Tracking not started: Accessibility not trusted", category: Logger.windowTracker)
            return
        }

        setupApplication()
        Logger.info("Started tracking Notes window", category: Logger.windowTracker)
    }

    func stopTracking() {
        removeObserver()
        application = nil
        currentFrame = nil
        onWindowFrameChanged?(nil)
        Logger.info("Stopped tracking Notes window", category: Logger.windowTracker)
    }

    func getCurrentFrame() -> WindowFrame? {
        return currentFrame
    }

    // MARK: - Private Methods

    private func setupApplication() {
        guard let notesApp = NSWorkspace.shared.runningApplications
            .first(where: { $0.bundleIdentifier == "com.apple.Notes" })
        else {
            Logger.warning("Notes app not found", category: Logger.windowTracker)
            return
        }

        let pid = notesApp.processIdentifier
        let element = AXUIElementCreateApplication(pid)
        let newApp = Application(element)

        let currentPid = try? application?.pid() ?? 0
        if pid == currentPid {
            return // Already tracking this app
        }

        application = newApp
        setupObserver(for: newApp)
        updateWindowFrame() // Initial update
    }

    private func setupObserver(for app: Application) {
        removeObserver()

        do {
            let pid = try app.pid()
            let newObserver = try Observer(processID: pid) { [weak self] observer, element, notification in
                switch notification {
                case .windowMoved, .windowResized, .focusedWindowChanged, .windowCreated:
                    self?.updateWindowFrame()
                default:
                    break
                }
            }

            // 监听应用级别的窗口事件
            try newObserver.addNotification(AXNotification.windowMoved, forElement: app)
            try newObserver.addNotification(AXNotification.windowResized, forElement: app)
            try newObserver.addNotification(AXNotification.focusedWindowChanged, forElement: app)
            try newObserver.addNotification(AXNotification.windowCreated, forElement: app)

            observer = newObserver
            Logger.debug("Observer set up for Notes app", category: Logger.windowTracker)
        } catch {
            Logger.error("Failed to create observer: \(error)", category: Logger.windowTracker)
        }
    }

    private func removeObserver() {
        observer?.stop()
        observer = nil
    }

    private func updateWindowFrame() {
        guard let app = application else {
            // Try to find the app again
            setupApplication()
            return
        }

        do {
            guard let focusedWindow: UIElement = try app.attribute(.focusedWindow) else {
                Logger.debug("No focused window", category: Logger.windowTracker)
                return
            }

            guard let position: CGPoint = try focusedWindow.attribute(.position),
                  let size: CGSize = try focusedWindow.attribute(.size) else {
                Logger.debug("Could not get window frame", category: Logger.windowTracker)
                return
            }

            let newFrame = WindowFrame(position: position, size: size)

            if newFrame != currentFrame {
                currentFrame = newFrame
                onWindowFrameChanged?(newFrame)
                Logger.debug("Window frame updated: \(newFrame.position) \(newFrame.size)", category: Logger.windowTracker)
            }
        } catch {
            Logger.error("Error updating window frame: \(error)", category: Logger.windowTracker)
        }
    }
}

extension NotesWindowTracker.WindowFrame: CustomStringConvertible {
    var description: String {
        "Frame(pos: \(position), size: \(size))"
    }
}
