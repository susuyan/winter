import Foundation
import Cocoa
import Combine

class NotesObserver: ObservableObject {
    private var timer: Timer?
    private var lastCaretIndex: Int?
    private var lastFrontmostPID: pid_t?
    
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
            if let focusedElement: UIElement = try uiApp.attribute(.focusedUIElement),
               let role = try focusedElement.role(),
               role == .textArea || role == .textField {
                updateSlashMenu(focusedElement: focusedElement, pid: app.processIdentifier)
            } else {
                lastCaretIndex = nil
                SlashMenuPanelController.shared.hide()
            }
        } catch {
            lastCaretIndex = nil
            SlashMenuPanelController.shared.hide()
        }
    }

    private func updateSlashMenu(focusedElement: UIElement, pid: pid_t) {
        if lastFrontmostPID != pid {
            lastCaretIndex = nil
            lastFrontmostPID = pid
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
            SlashMenuPanelController.shared.hide()
            return
        }

        if lastCaretIndex == caretIndex {
            return
        }
        lastCaretIndex = caretIndex
        print("[SlashMenu] caretIndex=\(caretIndex) selectedRange=(\(selectedRange.location),\(selectedRange.length))")

        let prevChar = previousCharacter(focusedElement: focusedElement, caretIndex: caretIndex)
        print("[SlashMenu] prevChar=\(prevChar ?? "nil")")
        guard prevChar == "/" else {
            SlashMenuPanelController.shared.hide()
            return
        }
        print("[SlashMenu] slash detected")

        guard let anchorRect = anchorRectForMenu(focusedElement: focusedElement, caretIndex: caretIndex) else {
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

    private func anchorRectForMenu(focusedElement: UIElement, caretIndex: Int) -> CGRect? {
        if caretIndex > 0 {
            let range = CFRange(location: caretIndex - 1, length: 1)
            if let rect = AXTextCaret.boundsForRange(element: focusedElement.element, range: range) {
                return rect
            }
        }

        let caretRange = CFRange(location: caretIndex, length: 0)
        if let rect = AXTextCaret.boundsForRange(element: focusedElement.element, range: caretRange) {
            return rect
        }

        if caretIndex > 0 {
            let caretPrevRange = CFRange(location: caretIndex - 1, length: 0)
            if let rect = AXTextCaret.boundsForRange(element: focusedElement.element, range: caretPrevRange) {
                return rect
            }
        }

        if let frame: CGRect = try? focusedElement.attribute(.frame) {
            return CGRect(x: frame.minX + 16, y: frame.maxY - 16, width: 0, height: 0)
        }

        return nil
    }
}
