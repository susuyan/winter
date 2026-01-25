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
            return nil
        }
        if let rect = value as? CGRect {
            return rect
        }
        return nil
    }

    private static func axValue(range: CFRange) -> AXValue? {
        var r = range
        return AXValueCreate(.cfRange, &r)
    }
}
