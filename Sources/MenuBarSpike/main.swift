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

print("\n=== Menu bar icon candidates (top-of-screen, narrow windows) ===")
let ownPID = ProcessInfo.processInfo.processIdentifier
let candidates = WindowEnumerator.menuBarIconCandidates(from: allWindows, excluding: ownPID)
for (index, window) in candidates.enumerated() {
    print("[\(index)] owner=\(window.ownerName) pid=\(window.ownerPID) bounds=\(window.bounds)")
}

if candidates.isEmpty {
    print("\nNo candidates found. Record this as a FAIL for the enumeration criterion in the spec.")
}
