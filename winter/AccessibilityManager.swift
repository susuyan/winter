import Foundation
import Cocoa
import Combine

class AccessibilityManager: ObservableObject {
    @Published var isTrusted: Bool = false
    
    static let shared = AccessibilityManager()
    
    init() {
        checkPermission()
    }
    
    func checkPermission() {
        isTrusted = UIElement.isProcessTrusted(withPrompt: false)
    }
    
    func requestPermission() {
        isTrusted = UIElement.isProcessTrusted(withPrompt: true)
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
