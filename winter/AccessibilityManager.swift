import Foundation
import Cocoa
import Combine

class AccessibilityManager: ObservableObject {
    @Published var isTrusted: Bool = false
    
    static let shared = AccessibilityManager()
    private var pollingTimer: Timer?
    
    init() {
        checkPermission()
    }
    
    func checkPermission() {
        isTrusted = UIElement.isProcessTrusted(withPrompt: false)
        if isTrusted {
            stopPolling()
        }
    }
    
    func requestPermission() {
        isTrusted = UIElement.isProcessTrusted(withPrompt: true)
        if !isTrusted {
            startPolling()
        }
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func startPolling() {
        stopPolling()
        var remainingChecks = 20
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            self.isTrusted = UIElement.isProcessTrusted(withPrompt: false)
            remainingChecks -= 1
            if self.isTrusted || remainingChecks <= 0 {
                self.stopPolling()
            }
        }
    }

    private func stopPolling() {
        pollingTimer?.invalidate()
        pollingTimer = nil
    }
}
