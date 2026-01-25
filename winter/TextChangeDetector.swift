import Foundation
import AppKit

/// 检测 Notes 中的文本变化，特别是斜杠输入
final class TextChangeDetector {
    // MARK: - Types

    struct SlashTrigger {
        let caretPosition: CGPoint      // 光标底部中心屏幕坐标 (Cocoa 坐标系: 左上角为原点)
        let caretHeight: CGFloat        // 光标高度
        let textBeforeSlash: String?    // 斜杠前的文本（可用于上下文命令）
    }

    // MARK: - Properties

    static let shared = TextChangeDetector()

    var onSlashDetected: ((SlashTrigger) -> Void)?

    private var application: Application?
    private var observer: Observer?
    private var lastSelectedTextRange: CFRange?
    private var windowFrame: CGRect?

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
        windowFrame = nil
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
            return // Already monitoring this app
        }

        application = newApp
        setupObserver(for: newApp)
    }

    private func setupObserver(for app: Application) {
        removeObserver()

        do {
            let pid = try app.pid()
            let newObserver = try Observer(processID: pid) { [weak self] observer, element, notification in
                switch notification {
                case .selectedTextChanged, .valueChanged:
                    self?.handleTextChange()
                default:
                    break
                }
            }

            // 监听文本变化事件
            try newObserver.addNotification(AXNotification.selectedTextChanged, forElement: app)
            try newObserver.addNotification(AXNotification.valueChanged, forElement: app)

            observer = newObserver
            Logger.debug("Text observer set up for Notes app", category: Logger.textDetector)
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

            // 获取窗口位置用于坐标转换
            if let focusedWindow: UIElement = try app.attribute(.focusedWindow) {
                if let newFrame: CGRect = try focusedWindow.attribute(.frame) {
                    self.windowFrame = newFrame
                }
            }

            // 检查光标位置是否改变（避免重复处理）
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
        // 必须有前置字符
        guard range.location > 0 else { return }

        // 获取光标前一个字符的范围
        let prevCharRange = CFRange(location: range.location - 1, length: 1)

        // 尝试获取光标坐标
        guard let caretRect = getCaretRect(for: prevCharRange, from: element) else {
            Logger.warning("Could not get caret rect for slash", category: Logger.textDetector)
            return
        }

        // 计算屏幕坐标
        let (screenPosition, caretHeight) = convertWindowToScreenCoordinates(caretRect: caretRect)

        let trigger = SlashTrigger(
            caretPosition: screenPosition,
            caretHeight: caretHeight,
            textBeforeSlash: nil
        )

        Logger.info("/ slash detected, position: \(screenPosition)", category: Logger.textDetector)
        onSlashDetected?(trigger)
    }

    private func getCaretRect(for range: CFRange, from element: UIElement) -> CGRect? {
        // 尝试使用新的系统级方法获取光标坐标
        if let position = AXTextCaret.getCursorScreenPosition() {
            // 返回一个屏幕坐标的 rect，光标高度默认 20
            Logger.debug("getCursorScreenPosition success: \(position)", category: Logger.textDetector)
            return CGRect(x: position.x, y: position.y, width: 2, height: 20)
        }

        // 备用方案：boundsForRange
        if let rect = AXTextCaret.boundsForRange(element: element.element, range: range) {
            Logger.debug("boundsForRange success: \(rect)", category: Logger.textDetector)
            return rect
        }

        Logger.warning("All caret rect retrieval methods failed", category: Logger.textDetector)
        return nil
    }

    private func convertWindowToScreenCoordinates(caretRect: CGRect) -> (CGPoint, CGFloat) {
        // 返回值：(光标底部中心屏幕坐标, 光标高度)

        guard let windowFrame else {
            Logger.warning("No window frame for coordinate conversion", category: Logger.textDetector)
            // 如果没有窗口位置，假设 caretRect 是屏幕坐标
            return (CGPoint(x: caretRect.midX, y: caretRect.maxY), caretRect.height)
        }

        // 光标坐标是相对于窗口左上角的相对坐标
        // Cocoa 坐标系：原点在左上角，Y 轴向下增加
        // 屏幕坐标 = 窗口左上角 + 光标相对位置

        // 光标中心点 X（屏幕坐标）
        let screenX = windowFrame.minX + caretRect.midX

        // 光标底部 Y（屏幕坐标）= 窗口顶部 + 光标 rect 的 Y + 光标高度
        let screenY = windowFrame.minY + caretRect.maxY

        // 光标高度
        let caretHeight = max(caretRect.height, 20) // 至少 20 点高度

        Logger.debug("Window: \(windowFrame.origin) size: \(windowFrame.size), CaretRect: \(caretRect), Screen: (\(screenX), \(screenY))", category: Logger.textDetector)

        return (CGPoint(x: screenX, y: screenY), caretHeight)
    }

}
