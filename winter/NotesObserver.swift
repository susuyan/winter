import Foundation
import Cocoa
import Combine

class NotesObserver: ObservableObject {
    private var timer: Timer?
    private var lastCaretIndex: Int?
    private var lastFrontmostPID: pid_t?
    private var lastWindowFrame: CGRect?
    
    static let shared = NotesObserver()
    
    init() {}
    
    func startMonitoring() {
        stopMonitoring()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.checkNotesFocus()
        }
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        lastCaretIndex = nil
        lastFrontmostPID = nil
        lastWindowFrame = nil
        SlashMenuPanelController.shared.hide()
    }
    
    private func checkNotesFocus() {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier == "com.apple.Notes" else {
            lastCaretIndex = nil
            lastFrontmostPID = nil
            SlashMenuPanelController.shared.hide()
            return
        }
        
        guard let uiApp = Application(app) else { return }
        
        do {
            let focusedWindow: UIElement? = try uiApp.attribute(.focusedWindow)
            let windowFrame: CGRect? = try focusedWindow?.attribute(.frame)
            if let focusedElement: UIElement = try uiApp.attribute(.focusedUIElement),
               let role = try focusedElement.role(),
               role == .textArea || role == .textField {
                updateSlashMenu(focusedElement: focusedElement, pid: app.processIdentifier, windowFrame: windowFrame)
            } else {
                lastCaretIndex = nil
                lastWindowFrame = nil
                SlashMenuPanelController.shared.hide()
            }
        } catch {
            lastCaretIndex = nil
            lastWindowFrame = nil
            SlashMenuPanelController.shared.hide()
        }
    }

    private func updateSlashMenu(focusedElement: UIElement, pid: pid_t, windowFrame: CGRect?) {
        if lastFrontmostPID != pid {
            lastCaretIndex = nil
            lastFrontmostPID = pid
            lastWindowFrame = nil
            SlashMenuPanelController.shared.hide()
        }

        guard let selectedRange: CFRange = try? focusedElement.attribute(.selectedTextRange) else {
            lastCaretIndex = nil
            SlashMenuPanelController.shared.hide()
            return
        }

        if selectedRange.location == kCFNotFound || selectedRange.location < 0 || selectedRange.length < 0 {
            lastCaretIndex = nil
            SlashMenuPanelController.shared.hide()
            return
        }

        let caretIndex = selectedRange.location + selectedRange.length
        if caretIndex <= 0 {
            lastCaretIndex = caretIndex
            lastWindowFrame = windowFrame
            SlashMenuPanelController.shared.hide()
            return
        }

        let caretChanged = lastCaretIndex != caretIndex
        let windowChanged = lastWindowFrame != windowFrame
        if !caretChanged && !windowChanged {
            return
        }
        if !caretChanged, !SlashMenuPanelController.shared.isVisible {
            lastWindowFrame = windowFrame
            return
        }

        lastCaretIndex = caretIndex
        lastWindowFrame = windowFrame
        print("[SlashMenu] caretIndex=\(caretIndex) selectedRange=(\(selectedRange.location),\(selectedRange.length))")
        if let windowFrame {
            print("[SlashMenu] windowFrame=\(windowFrame)")
        }

        let prevChar = previousCharacter(focusedElement: focusedElement, caretIndex: caretIndex)
        print("[SlashMenu] prevChar=\(prevChar ?? "nil")")
        guard prevChar == "/" else {
            SlashMenuPanelController.shared.hide()
            return
        }
        print("[SlashMenu] slash detected")

        guard let anchorRect = anchorRectForMenu(focusedElement: focusedElement, caretIndex: caretIndex, windowFrame: windowFrame) else {
            print("[SlashMenu] anchorRect=nil")
            SlashMenuPanelController.shared.hide()
            return
        }
        print("[SlashMenu] anchorRect=\(anchorRect)")

        SlashMenuPanelController.shared.show(anchorRect: anchorRect)
    }

    private func previousCharacter(focusedElement: UIElement, caretIndex: Int) -> String? {
        guard caretIndex > 0 else { return nil }

        let prevCharRange = CFRange(location: caretIndex - 1, length: 1)
        if let s = AXTextCaret.stringForRange(element: focusedElement.element, range: prevCharRange), !s.isEmpty {
            return s
        }

        if let valueString: String = try? focusedElement.attribute(.value) {
            let ns = valueString as NSString
            print("[SlashMenu] value.length=\(ns.length)")
            guard caretIndex - 1 < ns.length else { return nil }
            return ns.substring(with: NSRange(location: caretIndex - 1, length: 1))
        }

        if let valueAttributed: NSAttributedString = try? focusedElement.attribute(.value) {
            let ns = valueAttributed.string as NSString
            print("[SlashMenu] attributedValue.length=\(ns.length)")
            guard caretIndex - 1 < ns.length else { return nil }
            return ns.substring(with: NSRange(location: caretIndex - 1, length: 1))
        }

        return nil
    }

    private func anchorRectForMenu(focusedElement: UIElement, caretIndex: Int, windowFrame: CGRect?) -> CGRect? {
        if caretIndex > 0 {
            let range = CFRange(location: caretIndex - 1, length: 1)
            if let rect = boundsForRangeInScreen(focusedElement: focusedElement, range: range, windowFrame: windowFrame) {
                print("[SlashMenu] anchorSource=range(1)")
                return rect
            }
        }

        let caretRange = CFRange(location: caretIndex, length: 0)
        if let rect = boundsForRangeInScreen(focusedElement: focusedElement, range: caretRange, windowFrame: windowFrame) {
            print("[SlashMenu] anchorSource=caret(0)")
            return rect
        }

        if caretIndex > 0 {
            let caretPrevRange = CFRange(location: caretIndex - 1, length: 0)
            if let rect = boundsForRangeInScreen(focusedElement: focusedElement, range: caretPrevRange, windowFrame: windowFrame) {
                print("[SlashMenu] anchorSource=caretPrev(0)")
                return rect
            }
        }

        return nil
    }

    private func boundsForRangeInScreen(focusedElement: UIElement, range: CFRange, windowFrame: CGRect?) -> CGRect? {
        guard let raw = AXTextCaret.boundsForRange(element: focusedElement.element, range: range) else {
            return nil
        }

        let point = CGPoint(x: raw.midX, y: raw.midY)
        if NSScreen.screens.contains(where: { $0.frame.contains(point) }) {
            return raw
        }

        guard let windowFrame else { return raw }

        let localToScreenA = CGRect(
            x: windowFrame.minX + raw.minX,
            y: windowFrame.minY + raw.minY,
            width: raw.width,
            height: raw.height
        )
        let localToScreenB = CGRect(
            x: windowFrame.minX + raw.minX,
            y: windowFrame.maxY - raw.maxY,
            width: raw.width,
            height: raw.height
        )

        let midA = CGPoint(x: localToScreenA.midX, y: localToScreenA.midY)
        if NSScreen.screens.contains(where: { $0.frame.contains(midA) }) {
            return localToScreenA
        }

        let midB = CGPoint(x: localToScreenB.midX, y: localToScreenB.midY)
        if NSScreen.screens.contains(where: { $0.frame.contains(midB) }) {
            return localToScreenB
        }

        return localToScreenA
    }
}
