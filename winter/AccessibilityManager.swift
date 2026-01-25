import Foundation
import ApplicationServices
import AppKit

class AccessibilityManager: ObservableObject {
    @Published var isTrusted: Bool = false
    
    static let shared = AccessibilityManager()
    
    init() {
        checkPermission()
    }
    
    func checkPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        isTrusted = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
    
    func requestPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let result = AXIsProcessTrustedWithOptions(options as CFDictionary)
        isTrusted = result
    }
}
