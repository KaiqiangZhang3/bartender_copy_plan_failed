import CoreGraphics
import Foundation

struct WindowInfo {
    let windowID: CGWindowID
    let ownerName: String
    let ownerPID: pid_t
    let layer: Int
    let bounds: CGRect
    let name: String?
}

enum WindowEnumerator {
    static func listAllWindows() -> [WindowInfo] {
        let options: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: AnyObject]] else {
            return []
        }

        return infoList.compactMap { dict in
            guard
                let windowID = dict[kCGWindowNumber as String] as? CGWindowID,
                let ownerName = dict[kCGWindowOwnerName as String] as? String,
                let ownerPID = dict[kCGWindowOwnerPID as String] as? pid_t,
                let layer = dict[kCGWindowLayer as String] as? Int,
                let boundsDict = dict[kCGWindowBounds as String] as? [String: CGFloat]
            else {
                return nil
            }

            let bounds = CGRect(
                x: boundsDict["X"] ?? 0,
                y: boundsDict["Y"] ?? 0,
                width: boundsDict["Width"] ?? 0,
                height: boundsDict["Height"] ?? 0
            )

            return WindowInfo(
                windowID: windowID,
                ownerName: ownerName,
                ownerPID: ownerPID,
                layer: layer,
                bounds: bounds,
                name: dict[kCGWindowName as String] as? String
            )
        }
    }

    static func menuBarIconCandidates(from windows: [WindowInfo], excluding ownPID: pid_t) -> [WindowInfo] {
        windows.filter { window in
            window.ownerPID != ownPID
                && window.bounds.origin.y >= 0
                && window.bounds.origin.y < 30
                && window.bounds.height > 0
                && window.bounds.height <= 40
                && window.bounds.width > 0
                && window.bounds.width <= 200
        }
    }
}
