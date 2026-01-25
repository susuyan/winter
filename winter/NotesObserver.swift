import Foundation
import AppKit
import ApplicationServices

class NotesObserver: ObservableObject {
    private var timer: Timer?
    
    static let shared = NotesObserver()
    
    init() {}
    
    func startMonitoring() {
        stopMonitoring()
        print("Starting Notes monitoring...")
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkNotesFocus()
        }
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        print("Stopped Notes monitoring.")
    }
    
    private func checkNotesFocus() {
        // Check if Notes is the frontmost application
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier == "com.apple.Notes" else {
            return
        }
        
        let pid = app.processIdentifier
        let axApp = AXUIElementCreateApplication(pid)
        
        var focusedElement: AnyObject?
        let result = AXUIElementCopyAttributeValue(axApp, kAXFocusedUIElementAttribute as CFString, &focusedElement)
        
        if result == .success, let element = focusedElement {
            let axElement = element as! AXUIElement
            var role: AnyObject?
            let roleResult = AXUIElementCopyAttributeValue(axElement, kAXRoleAttribute as CFString, &role)
            
            if roleResult == .success, let roleStr = role as? String {
                // Notes body usually has role AXTextArea
                if roleStr == kAXTextAreaRole as String {
                    print("Notes input cursor detected")
                }
            }
        }
    }
}
