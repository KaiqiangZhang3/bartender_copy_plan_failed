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

func waitForEnter(_ message: String) {
    print(message)
    _ = readLine()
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

guard !candidates.isEmpty else {
    print("\nNo candidates found. Record this as a FAIL for the enumeration criterion and stop here.")
    exit(0)
}

print("\nEnter the index of the icon to move (from the candidate list above):")
guard let input = readLine(), let chosenIndex = Int(input), candidates.indices.contains(chosenIndex) else {
    print("Invalid index entered, aborting.")
    exit(1)
}

let target = candidates[chosenIndex]
print("Chosen target: \(target.ownerName) at \(target.bounds)")

guard let element = IconMover.findStatusItemElement(forPID: target.ownerPID, matchingBounds: target.bounds) else {
    print("Could not locate a matching AXUIElement for this icon. Record this as a FAIL for the AX-lookup step and stop here.")
    exit(0)
}

guard let originalPosition = IconMover.currentPosition(of: element) else {
    print("Could not read AXPosition of the matched element. Record this as a FAIL and stop here.")
    exit(0)
}
print("Original AX position: \(originalPosition)")

let offScreenPosition = CGPoint(x: originalPosition.x + 3000, y: originalPosition.y)
print("\n=== Moving icon off-screen to \(offScreenPosition) ===")
let moveOutSucceeded = IconMover.setPosition(of: element, to: offScreenPosition)
print("setPosition call returned: \(moveOutSucceeded)")
waitForEnter("Look at the menu bar now. Did the icon disappear? Press Enter to move it back.")

print("\n=== Restoring original position \(originalPosition) ===")
let moveBackSucceeded = IconMover.setPosition(of: element, to: originalPosition)
print("setPosition call returned: \(moveBackSucceeded)")
waitForEnter("Look at the menu bar now. Is the icon back in place, and does clicking it still open its menu normally? Press Enter to finish.")

print("\nDone. Write up your observations in the spike results doc:")
print("1. Did the candidate list include the icon you targeted?")
print("2. Did the icon visually disappear when moved off-screen?")
print("3. Did it reappear in the right place and behave normally afterward?")
