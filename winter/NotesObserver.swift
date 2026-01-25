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
            lastWindowFrame = nil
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
                updateSlashMenu(focusedElement: focusedElement, pid: app.processIdentifier, windowFrame: windowFrame, focusedWindow: focusedWindow)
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

    private func updateSlashMenu(focusedElement: UIElement, pid: pid_t, windowFrame: CGRect?, focusedWindow: UIElement?) {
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

        guard let anchorRect = anchorRectForMenu(focusedElement: focusedElement, caretIndex: caretIndex, windowFrame: windowFrame, focusedWindow: focusedWindow) else {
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

    private func anchorRectForMenu(focusedElement: UIElement, caretIndex: Int, windowFrame: CGRect?, focusedWindow: UIElement?) -> CGRect? {
        var candidates = [focusedElement]
        candidates.append(contentsOf: collectDescendants(root: focusedElement, maxDepth: 4, maxCount: 40))

        for candidate in candidates {
            if let rect = anchorRectFromCandidate(candidate: candidate, caretIndex: caretIndex, windowFrame: windowFrame) {
                return rect
            }
        }

        if let windowFrame {
            print("[SlashMenu] anchorFallback=windowFrameOnly")
            return CGRect(x: windowFrame.midX, y: windowFrame.midY, width: 0, height: 0)
        }

        if let focusedWindowFrame: CGRect = try? focusedWindow?.attribute(.frame) {
            print("[SlashMenu] anchorFallback=focusedWindowFrameOnly")
            return CGRect(x: focusedWindowFrame.midX, y: focusedWindowFrame.midY, width: 0, height: 0)
        }

        return nil
    }

    private func anchorRectFromCandidate(candidate: UIElement, caretIndex: Int, windowFrame: CGRect?) -> CGRect? {
        if caretIndex > 0 {
            let range = CFRange(location: caretIndex - 1, length: 1)
            if let rect = boundsForRangeInScreen(element: candidate, range: range, windowFrame: windowFrame) {
                if let role = try? candidate.role() {
                    print("[SlashMenu] anchorSource=range(1) role=\(role.rawValue)")
                } else {
                    print("[SlashMenu] anchorSource=range(1)")
                }
                return rect
            }
        }

        let caretRange = CFRange(location: caretIndex, length: 0)
        if let rect = boundsForRangeInScreen(element: candidate, range: caretRange, windowFrame: windowFrame) {
            if let role = try? candidate.role() {
                print("[SlashMenu] anchorSource=caret(0) role=\(role.rawValue)")
            } else {
                print("[SlashMenu] anchorSource=caret(0)")
            }
            return rect
        }

        if caretIndex > 0 {
            let caretPrevRange = CFRange(location: caretIndex - 1, length: 0)
            if let rect = boundsForRangeInScreen(element: candidate, range: caretPrevRange, windowFrame: windowFrame) {
                if let role = try? candidate.role() {
                    print("[SlashMenu] anchorSource=caretPrev(0) role=\(role.rawValue)")
                } else {
                    print("[SlashMenu] anchorSource=caretPrev(0)")
                }
                return rect
            }
        }

        return nil
    }

    private func boundsForRangeInScreen(element: UIElement, range: CFRange, windowFrame: CGRect?) -> CGRect? {
        guard let raw = AXTextCaret.boundsForRange(element: element.element, range: range) else {
            return nil
        }

        if let windowFrame, rawLooksLikeLocalCoordinates(raw: raw, windowFrame: windowFrame) {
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

            if isRectOnAnyScreen(localToScreenA) {
                return localToScreenA
            }
            if isRectOnAnyScreen(localToScreenB) {
                return localToScreenB
            }
            return localToScreenA
        }

        if isRectOnAnyScreen(raw) {
            return raw
        }

        guard let windowFrame else { return raw }
        let localToScreen = CGRect(
            x: windowFrame.minX + raw.minX,
            y: windowFrame.minY + raw.minY,
            width: raw.width,
            height: raw.height
        )
        return localToScreen
    }

    private func rawLooksLikeLocalCoordinates(raw: CGRect, windowFrame: CGRect) -> Bool {
        if raw.width < 0 || raw.height < 0 { return false }
        if raw.maxX <= windowFrame.width + 2,
           raw.maxY <= windowFrame.height + 2,
           raw.minX >= -2,
           raw.minY >= -2 {
            return true
        }
        return false
    }

    private func isRectOnAnyScreen(_ rect: CGRect) -> Bool {
        let p = CGPoint(x: rect.midX, y: rect.midY)
        return NSScreen.screens.contains(where: { $0.frame.contains(p) })
    }

    private func collectDescendants(root: UIElement, maxDepth: Int, maxCount: Int) -> [UIElement] {
        if maxDepth <= 0 || maxCount <= 0 { return [] }

        var results: [UIElement] = []
        var queue: [(UIElement, Int)] = [(root, 0)]

        while let (node, depth) = queue.first {
            queue.removeFirst()
            if depth >= maxDepth { continue }

            if let children: [UIElement] = try? node.attribute(.children) {
                for child in children {
                    if results.count >= maxCount { return results }
                    results.append(child)
                    queue.append((child, depth + 1))
                }
            }
        }

        return results
    }
}
