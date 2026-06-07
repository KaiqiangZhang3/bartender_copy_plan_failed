# Menu Bar Icon Repositioning Spike Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and run a minimal Swift command-line tool that determines whether macOS Tahoe 26.5 still allows enumerating other apps' menu bar icon windows (via `CGWindowListCopyWindowInfo`) and repositioning them on/off screen (via the Accessibility API), producing a clear pass/fail verdict for the spec at `docs/superpowers/specs/2026-06-07-menubar-icon-spike-design.md`.

**Architecture:** A single Swift Package Manager executable target (`MenuBarSpike`) that runs as an interactive CLI. It enumerates on-screen windows, filters down to menu-bar-icon-shaped candidates, lets the user pick a target, moves it off-screen, pauses for visual confirmation, moves it back, and pauses again — printing diagnostics at each step.

**Tech Stack:** Swift 5.9+, Swift Package Manager, CoreGraphics (`CGWindowListCopyWindowInfo`), ApplicationServices/Accessibility (`AXUIElement` APIs).

**On testing approach:** This code drives live OS state — real menu bar icons, real system permissions — and its correctness can only be judged by looking at the actual screen. There's no meaningful way to write a red/green unit test for "did the icon visually disappear from the menu bar." So instead of TDD's red-green loop, each task's verification step is "build, run, and check that the printed output and on-screen behavior match the documented expectation." That's the right verification method for exploratory systems code like this — it's a deliberate substitution, not a skipped step.

---

### Task 1: Project scaffold + git setup

**Files:**
- Create: `Package.swift`
- Create: `Sources/MenuBarSpike/main.swift`
- Create: `.gitignore`

- [ ] **Step 1: Initialize the git repo**

Run: `git init` (from `/Users/kaiqiangzhang/Documents/developing/btd_testandplan`)
Expected: `Initialized empty Git repository in .../btd_testandplan/.git/`

- [ ] **Step 2: Create `.gitignore`**

```
.build/
.swiftpm/
```

- [ ] **Step 3: Create `Package.swift`**

```swift
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MenuBarSpike",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MenuBarSpike",
            path: "Sources/MenuBarSpike"
        )
    ]
)
```

- [ ] **Step 4: Create a minimal `Sources/MenuBarSpike/main.swift`**

```swift
import Foundation

print("MenuBarSpike starting up")
```

- [ ] **Step 5: Build the package**

Run: `swift build`
Expected: `Build complete!` with no errors

- [ ] **Step 6: Run it**

Run: `swift run MenuBarSpike`
Expected output includes the line: `MenuBarSpike starting up`

- [ ] **Step 7: Commit**

```bash
git add Package.swift .gitignore Sources/MenuBarSpike/main.swift
git commit -m "chore: scaffold MenuBarSpike SPM executable"
```

---

### Task 2: Enumerate all on-screen windows + Accessibility permission gate

**Files:**
- Create: `Sources/MenuBarSpike/WindowEnumerator.swift`
- Modify: `Sources/MenuBarSpike/main.swift`

- [ ] **Step 1: Write `Sources/MenuBarSpike/WindowEnumerator.swift`**

```swift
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
}
```

- [ ] **Step 2: Replace `Sources/MenuBarSpike/main.swift` with the enumeration flow**

```swift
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
```

We gate on Accessibility permission here (one task early) even though enumeration itself doesn't need it — Task 4/5 will, and granting it now avoids an interruption mid-flow later.

- [ ] **Step 3: Build**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 4: Run it for the first time**

Run: `swift run MenuBarSpike`
Expected: it prints the Accessibility-permission message and exits with status 1 — this is correct on a fresh machine, since the binary hasn't been trusted yet.

- [ ] **Step 5: Grant Accessibility permission**

Open System Settings → Privacy & Security → Accessibility, and enable the entry that appeared for the `MenuBarSpike` binary (it will be listed by its build path under `.build/`). This is a manual, one-time step.

- [ ] **Step 6: Run it again**

Run: `swift run MenuBarSpike`
Expected: it prints `=== Enumerating all on-screen windows (sorted by layer) ===` followed by one line per window, showing `layer=`, `owner=`, `pid=`, `bounds=`, `name=`. Visually scan the list for owners you recognize from your actual menu bar (e.g., Control Center, Bartender, your Wi-Fi/Bluetooth menu extras) — their presence here confirms `CGWindowListCopyWindowInfo` can see third-party menu bar icon windows on this OS version.

- [ ] **Step 7: Commit**

```bash
git add Sources/MenuBarSpike/WindowEnumerator.swift Sources/MenuBarSpike/main.swift
git commit -m "feat: enumerate on-screen windows with layer, owner, and bounds"
```

---

### Task 3: Filter down to menu-bar-icon-shaped candidates

**Files:**
- Modify: `Sources/MenuBarSpike/WindowEnumerator.swift`
- Modify: `Sources/MenuBarSpike/main.swift`

Menu bar icons share a recognizable geometric signature: they sit at the very top of the screen (`y` close to `0`) and are short and narrow. Filtering on that shape — rather than guessing at a `kCGWindowLayer` magic number that may differ on this OS version — keeps the filter robust without hardcoding an unverified constant.

- [ ] **Step 1: Append a candidate filter to `Sources/MenuBarSpike/WindowEnumerator.swift`**

Add this `static func` inside the existing `enum WindowEnumerator { ... }`, right after `listAllWindows()`:

```swift
    static func menuBarIconCandidates(from windows: [WindowInfo], excluding ownPID: pid_t) -> [WindowInfo] {
        windows.filter { window in
            window.ownerPID != ownPID
                && window.bounds.origin.y >= 0
                && window.bounds.origin.y < 30
                && window.bounds.height > 0
                && window.bounds.height <= 30
                && window.bounds.width > 0
                && window.bounds.width <= 200
        }
    }
```

- [ ] **Step 2: Append the candidate-printing block to the end of `Sources/MenuBarSpike/main.swift`**

```swift

print("\n=== Menu bar icon candidates (top-of-screen, narrow windows) ===")
let ownPID = ProcessInfo.processInfo.processIdentifier
let candidates = WindowEnumerator.menuBarIconCandidates(from: allWindows, excluding: ownPID)
for (index, window) in candidates.enumerated() {
    print("[\(index)] owner=\(window.ownerName) pid=\(window.ownerPID) bounds=\(window.bounds)")
}

if candidates.isEmpty {
    print("\nNo candidates found. Record this as a FAIL for the enumeration criterion in the spec.")
}
```

- [ ] **Step 3: Build and run**

Run: `swift build && swift run MenuBarSpike`
Expected: after the full window list, a shorter `[index] owner=... bounds=...` list appears. Cross-check it against your actual menu bar — count roughly how many icons you see there versus how many are listed. They should be in the same ballpark (a perfect match isn't required; this is about confirming the filter finds *real* menu bar icons, not about precision).

- [ ] **Step 4: Commit**

```bash
git add Sources/MenuBarSpike/WindowEnumerator.swift Sources/MenuBarSpike/main.swift
git commit -m "feat: filter enumerated windows to menu bar icon candidates"
```

---

### Task 4: Locate the AXUIElement for an icon and read/write its position

**Files:**
- Create: `Sources/MenuBarSpike/IconMover.swift`

`CGWindowListCopyWindowInfo` tells us *where* an icon is, but moving it requires the Accessibility API, which speaks in `AXUIElement`s, not `CGWindowID`s. There's no public API to go directly from one to the other, so we find the right `AXUIElement` by walking the owning app's extras-menu-bar children and matching on position/size — the same approach used by Hidden Bar and similar tools.

- [ ] **Step 1: Create `Sources/MenuBarSpike/IconMover.swift`**

```swift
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
```

- [ ] **Step 2: Build**

Run: `swift build`
Expected: `Build complete!` with no errors. (Nothing calls this code yet — this step only proves it compiles and links against `ApplicationServices`.)

- [ ] **Step 3: Commit**

```bash
git add Sources/MenuBarSpike/IconMover.swift
git commit -m "feat: add AXUIElement lookup and position read/write helpers"
```

---

### Task 5: Wire up the interactive move-out / move-back flow

**Files:**
- Modify: `Sources/MenuBarSpike/main.swift`

- [ ] **Step 1: Replace `Sources/MenuBarSpike/main.swift` with the full interactive flow**

```swift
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
```

- [ ] **Step 2: Build**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 3: Run the full flow end to end**

Run: `swift run MenuBarSpike`

Walk through it interactively:
- When the candidate list prints, type the index of an icon you can clearly identify in your real menu bar and press Enter.
- It prints `Chosen target: ...` and `Original AX position: ...`, then `setPosition call returned: true/false`, then pauses with "Did the icon disappear?" — look at the actual menu bar before pressing Enter.
- After you press Enter, it restores the position and pauses again with "Is the icon back in place...?" — check both that it's visually present and that clicking it still opens its normal menu.

Expected: both `setPosition` calls return `true`, the icon visibly disappears and reappears in the right spot, and it remains clickable/functional afterward.

- [ ] **Step 4: Commit**

```bash
git add Sources/MenuBarSpike/main.swift
git commit -m "feat: wire up interactive icon move-out and move-back flow"
```

---

### Task 6: Record the verdict

**Files:**
- Create: `docs/superpowers/specs/2026-06-07-menubar-icon-spike-results.md`

- [ ] **Step 1: Write up the results**

Based on what you observed in Task 5, write `docs/superpowers/specs/2026-06-07-menubar-icon-spike-results.md` covering:
- Which icon you targeted (owner name, bundle/process info from the printed output)
- The raw printed output for the enumeration, candidate list, chosen target, and both `setPosition` return values
- Your visual observations at each pause point (did it disappear, did it come back, did it still work)
- The final verdict against the spec's pass/fail criteria: **PASS** (proceed to design the full replacement app on the window-repositioning architecture) or **FAIL** (the architecture needs to change — note specifically which step failed and how)

Use real content captured from your actual run — this file is the artifact that the next design conversation will be based on, so it needs to reflect what actually happened, not a template.

- [ ] **Step 2: Commit**

```bash
git add docs/superpowers/specs/2026-06-07-menubar-icon-spike-results.md
git commit -m "docs: record menu bar icon repositioning spike results"
```
