import Foundation
import ApplicationServices

enum AXTextCaret {
    static func stringForRange(element: AXUIElement, range: CFRange) -> String? {
        guard let axRange = axValue(range: range) else { return nil }
        var value: AnyObject?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            Attribute.stringForRangeParameterized.rawValue as CFString,
            axRange,
            &value
        )
        if error == .success, let result = value as? String {
            return result
        }

        value = nil
        let attributedError = AXUIElementCopyParameterizedAttributeValue(
            element,
            Attribute.attributedStringForRangeParameterized.rawValue as CFString,
            axRange,
            &value
        )
        if attributedError == .success, let attributed = value as? NSAttributedString {
            return attributed.string
        }

        return nil
    }

    static func boundsForRange(element: AXUIElement, range: CFRange) -> CGRect? {
        Logger.debug("boundsForRange request: range=\(range)", category: Logger.textDetector)

        guard let axRange = axValue(range: range) else {
            Logger.debug("boundsForRange: failed to create AXValue for range", category: Logger.textDetector)
            return nil
        }

        var value: AnyObject?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            Attribute.boundsForRangeParameterized.rawValue as CFString,
            axRange,
            &value
        )

        Logger.debug("boundsForRange: error=\(error.rawValue), value type=\(value.map { String(describing: type(of: $0)) } ?? "nil")", category: Logger.textDetector)

        guard error == .success else { return nil }
        if let value, CFGetTypeID(value) == AXValueGetTypeID() {
            let axValue = value as! AXValue
            var rect = CGRect.zero
            if AXValueGetType(axValue) == .cgRect, AXValueGetValue(axValue, .cgRect, &rect) {
                Logger.debug("boundsForRange success: \(rect)", category: Logger.textDetector)
                return rect
            }
            Logger.debug("boundsForRange: AXValue is not CGRect", category: Logger.textDetector)
            return nil
        }
        if let rect = value as? CGRect {
            Logger.debug("boundsForRange success (direct): \(rect)", category: Logger.textDetector)
            return rect
        }
        Logger.debug("boundsForRange: value is not AXValue or CGRect", category: Logger.textDetector)
        return nil
    }

    // 新增：获取光标屏幕位置
    static func getCursorScreenPosition() -> CGPoint? {
        Logger.debug("getCursorScreenPosition: start", category: Logger.textDetector)

        // 1. 获取系统级无障碍对象
        let systemWideElement = AXUIElementCreateSystemWide()

        // 2. 获取当前获得焦点的元素
        var focusedElement: AnyObject?
        let result = AXUIElementCopyAttributeValue(systemWideElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)

        guard result == .success, let element = focusedElement as! AXUIElement? else {
            Logger.debug("getCursorScreenPosition: no focused element", category: Logger.textDetector)
            return nil
        }

        // 3. 获取当前选中的范围 (Selected Text Range)
        var rangeValue: AnyObject?
        let rangeResult = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeValue)

        guard rangeResult == .success, let range = rangeValue else {
            Logger.debug("getCursorScreenPosition: no selected text range", category: Logger.textDetector)
            return nil
        }

        // 4. 将范围转换为屏幕坐标矩形
        var boundsValue: AnyObject?
        let boundsResult = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            range,
            &boundsValue
        )

        if boundsResult == .success, let bounds = boundsValue {
            // 5. 提取矩形信息
            var rect = CGRect.zero
            if AXValueGetValue(bounds as! AXValue, .cgRect, &rect) {
                Logger.debug("getCursorScreenPosition success: \(rect)", category: Logger.textDetector)
                return CGPoint(x: rect.midX, y: rect.maxY)  // 返回光标底部中心点
            }
        }

        Logger.debug("getCursorScreenPosition failed", category: Logger.textDetector)
        return nil
    }

    private static func axValue(range: CFRange) -> AXValue? {
        var r = range
        return AXValueCreate(.cfRange, &r)
    }
}
