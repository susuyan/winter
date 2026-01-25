import Foundation
import Cocoa
import Combine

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
        
        // Use AXSwift to wrap the application
        // Initialize Application from NSRunningApplication
        guard let uiApp = Application(app) else { return }
        
        do {
            // Get focused element
            // UIElement.attribute(.focusedUIElement) returns UIElement?
            if let focusedElement: UIElement = try uiApp.attribute(.focusedUIElement),
               let role = try focusedElement.role(),
               role == .textArea {
                print("Notes input cursor detected")
            }
        } catch {
            // Ignore errors (e.g. if attribute not supported or timeout)
        }
    }
}
