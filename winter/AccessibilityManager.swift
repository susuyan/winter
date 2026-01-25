import Foundation
import Cocoa
import Combine
// No import AXSwift needed if sources are in the same target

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
}
