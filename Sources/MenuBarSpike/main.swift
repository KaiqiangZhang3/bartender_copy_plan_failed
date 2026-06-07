import ApplicationServices
import CoreGraphics
import Foundation

func requireAccessibilityPermission() {
    let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
    let trusted = AXIsProcessTrustedWithOptions(options)
    if !trusted {
        print("Accessibility permission not granted yet.")
        print("Grant it in System Settings > Privacy & Security > Accessibility, then re-run this program.")
        exit(1)
    }
}

requireAccessibilityPermission()

print("=== Enumerating all on-screen windows (sorted by layer) ===")
let allWindows = WindowEnumerator.listAllWindows()
for window in allWindows.sorted(by: { $0.layer < $1.layer }) {
    print("layer=\(window.layer) owner=\(window.ownerName) pid=\(window.ownerPID) bounds=\(window.bounds) name=\(window.name ?? "<nil>")")
}
