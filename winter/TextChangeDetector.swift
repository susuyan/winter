import Foundation
import AppKit

/// 检测 Notes 中的文本变化，特别是斜杠输入
final class TextChangeDetector {
    // MARK: - Types

    struct SlashTrigger {
        let caretPosition: CGPoint      // 光标底部中心屏幕坐标 (Core Graphics 坐标系)
        let caretHeight: CGFloat        // 光标高度
        let textBeforeSlash: String?    // 斜杠前的文本
    }

    // MARK: - Properties

    static let shared = TextChangeDetector()

    var onSlashDetected: ((SlashTrigger) -> Void)?

    private var application: Application?
    private var observer: Observer?
    private var lastSelectedTextRange: CFRange?

    // MARK: - Lifecycle

    private init() {}

    // MARK: - Public Methods

    func startDetection() {
        guard AccessibilityManager.shared.isTrusted else {
            Logger.warning("Detection not started: Accessibility not trusted", category: Logger.textDetector)
            return
        }

        setupApplication()
        Logger.info("Started text change detection", category: Logger.textDetector)
    }

    func stopDetection() {
        removeObserver()
        application = nil
        lastSelectedTextRange = nil
        Logger.info("Stopped text change detection", category: Logger.textDetector)
    }

    // MARK: - Private Methods

    private func setupApplication() {
        guard let notesApp = NSWorkspace.shared.runningApplications
            .first(where: { $0.bundleIdentifier == "com.apple.Notes" })
        else {
            Logger.warning("Notes app not found", category: Logger.textDetector)
            return
        }

        let pid = notesApp.processIdentifier
        let element = AXUIElementCreateApplication(pid)
        let newApp = Application(element)

        let currentPid = try? application?.pid() ?? 0
        if pid == currentPid {
            return
        }

        application = newApp
        setupObserver(for: newApp)
    }

    private func setupObserver(for app: Application) {
        removeObserver()

        do {
            let pid = try app.pid()
            let newObserver = try Observer(processID: pid) { [weak self] _, _, notification in
                switch notification {
                case .selectedTextChanged, .valueChanged:
                    self?.handleTextChange()
                default:
                    break
                }
            }

            try newObserver.addNotification(AXNotification.selectedTextChanged, forElement: app)
            try newObserver.addNotification(AXNotification.valueChanged, forElement: app)

            observer = newObserver
            Logger.debug("Text observer set up", category: Logger.textDetector)
        } catch {
            Logger.error("Failed to create text observer: \(error)", category: Logger.textDetector)
        }
    }

    private func removeObserver() {
        observer?.stop()
        observer = nil
    }

    private func handleTextChange() {
        if application == nil {
            setupApplication()
        }
        guard let app = application else { return }

        do {
            guard let focusedElement: UIElement = try app.attribute(.focusedUIElement) else {
                Logger.debug("No focused element", category: Logger.textDetector)
                return
            }

            guard let range: CFRange = try focusedElement.attribute(.selectedTextRange) else {
                Logger.debug("No selected text range", category: Logger.textDetector)
                return
            }

            if let lastRange = lastSelectedTextRange,
               lastRange.location == range.location,
               lastRange.length == range.length {
                return
            }

            lastSelectedTextRange = range
            Logger.debug("Cursor at: \(range.location)", category: Logger.textDetector)

            checkForSlash(element: focusedElement, range: range)

        } catch {
            Logger.debug("Error handling text change: \(error)", category: Logger.textDetector)
        }
    }

    private func checkForSlash(element: UIElement, range: CFRange) {
        guard range.location > 0 else { return }

        let prevCharRange = CFRange(location: range.location - 1, length: 1)

        guard let caretRect = getCaretRect(for: prevCharRange, from: element) else {
            Logger.warning("Could not get caret rect", category: Logger.textDetector)
            return
        }

        let trigger = SlashTrigger(
            caretPosition: CGPoint(x: caretRect.midX, y: caretRect.maxY),
            caretHeight: caretRect.height,
            textBeforeSlash: nil
        )

        Logger.info("/ slash detected, position: \(trigger.caretPosition)", category: Logger.textDetector)
        onSlashDetected?(trigger)
    }

    private func getCaretRect(for range: CFRange, from element: UIElement) -> CGRect? {
        if let position = AXTextCaret.getCursorScreenPosition() {
            return CGRect(x: position.x, y: position.y, width: 2, height: 20)
        }

        if let rect = AXTextCaret.boundsForRange(element: element.element, range: range) {
            return rect
        }

        return nil
    }
}
