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

        let prevCharRange = CFRange(location: caretIndex - 1, length: 1)
        let prevChar = AXTextCaret.stringForRange(element: focusedElement.element, range: prevCharRange)
        print("[SlashMenu] prevChar=\(prevChar ?? "nil")")
        guard prevChar == "/" else {
            SlashMenuPanelController.shared.hide()
            return
        }
        print("[SlashMenu] slash detected")

        let anchorRange = CFRange(location: caretIndex - 1, length: 1)
        guard let anchorRect = AXTextCaret.boundsForRange(element: focusedElement.element, range: anchorRange) else {
            SlashMenuPanelController.shared.hide()
            return
        }
        print("[SlashMenu] anchorRect=\(anchorRect)")

        SlashMenuPanelController.shared.show(anchorRect: anchorRect)
    }
}
