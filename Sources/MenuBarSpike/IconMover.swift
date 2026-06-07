import ApplicationServices
import CoreGraphics
import Foundation

enum IconMover {
    static func findStatusItemElement(forPID pid: pid_t, matchingBounds targetBounds: CGRect) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(pid)

        var menuBarValue: AnyObject?
        guard AXUIElementCopyAttributeValue(appElement, kAXExtrasMenuBarAttribute as CFString, &menuBarValue) == .success,
              let menuBarValue = menuBarValue else {
            return nil
        }
        let menuBarElement = menuBarValue as! AXUIElement

        var childrenValue: AnyObject?
        guard AXUIElementCopyAttributeValue(menuBarElement, kAXChildrenAttribute as CFString, &childrenValue) == .success,
              let children = childrenValue as? [AXUIElement] else {
            return nil
        }

        return children.first { child in
            guard let bounds = elementBounds(of: child) else { return false }
            return boundsRoughlyMatch(bounds, targetBounds)
        }
    }

    static func elementBounds(of element: AXUIElement) -> CGRect? {
        guard let position = currentPosition(of: element) else { return nil }

        var sizeValue: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let sizeValue = sizeValue else {
            return nil
        }
        var size = CGSize.zero
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)

        return CGRect(origin: position, size: size)
    }

    static func currentPosition(of element: AXUIElement) -> CGPoint? {
        var positionValue: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionValue) == .success,
              let positionValue = positionValue else {
            return nil
        }
        var point = CGPoint.zero
        AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
        return point
    }

    @discardableResult
    static func setPosition(of element: AXUIElement, to point: CGPoint) -> Bool {
        var mutablePoint = point
        guard let value = AXValueCreate(.cgPoint, &mutablePoint) else { return false }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value) == .success
    }

    private static func boundsRoughlyMatch(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.origin.x - b.origin.x) < 2
            && abs(a.origin.y - b.origin.y) < 2
            && abs(a.width - b.width) < 2
            && abs(a.height - b.height) < 2
    }
}
