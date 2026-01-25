import Foundation
import ApplicationServices

enum AXTextCaret {
    /// 获取光标在屏幕上的位置
    static func getCursorScreenPosition() -> CGPoint? {
        let systemWideElement = AXUIElementCreateSystemWide()

        var focusedElement: AnyObject?
        let result = AXUIElementCopyAttributeValue(systemWideElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)

        guard result == .success, let element = focusedElement as! AXUIElement? else {
            return nil
        }

        var rangeValue: AnyObject?
        let rangeResult = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeValue)

        guard rangeResult == .success, let range = rangeValue else {
            return nil
        }

        var boundsValue: AnyObject?
        let boundsResult = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            range,
            &boundsValue
        )

        if boundsResult == .success, let bounds = boundsValue {
            var rect = CGRect.zero
            if AXValueGetValue(bounds as! AXValue, .cgRect, &rect) {
                return CGPoint(x: rect.midX, y: rect.maxY)
            }
        }

        return nil
    }

    /// 获取指定文本范围的边界矩形
    static func boundsForRange(element: AXUIElement, range: CFRange) -> CGRect? {
        guard let axRange = axValue(range: range) else { return nil }

        var value: AnyObject?
        let error = AXUIElementCopyParameterizedAttributeValue(
            element,
            Attribute.boundsForRangeParameterized.rawValue as CFString,
            axRange,
            &value
        )

        guard error == .success else { return nil }

        if let value, CFGetTypeID(value) == AXValueGetTypeID() {
            let axValue = value as! AXValue
            var rect = CGRect.zero
            if AXValueGetType(axValue) == .cgRect, AXValueGetValue(axValue, .cgRect, &rect) {
                return rect
            }
        }

        if let rect = value as? CGRect {
            return rect
        }

        return nil
    }

    /// 获取指定文本范围的字符串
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

    private static func axValue(range: CFRange) -> AXValue? {
        var r = range
        return AXValueCreate(.cfRange, &r)
    }
}
