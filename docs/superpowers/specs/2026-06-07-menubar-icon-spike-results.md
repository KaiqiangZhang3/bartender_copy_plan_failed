# Spike Results: Menu Bar Icon Enumeration & Repositioning on macOS Tahoe 26.5

Spec: `docs/superpowers/specs/2026-06-07-menubar-icon-spike-design.md`
Plan: `docs/superpowers/plans/2026-06-07-menubar-icon-spike.md`
Code: `MenuBarSpike` SPM executable in this repo (commits `7e6bfff`..`83164e4`, plus fix `273f48c`)

## Verdict: **FAIL** — the classic window-repositioning technique is not viable on this OS

The mechanism that Bartender, Hidden Bar, and Vanilla rely on — enumerate a
third-party app's `NSStatusItem` window via `CGWindowListCopyWindowInfo`,
then move it via `AXUIElementSetAttributeValue(kAXPositionAttribute)` on a
matching `AXUIElement` found under that app's `kAXExtrasMenuBarAttribute` —
**does not work on macOS Tahoe 26.5**. The break happens before any
repositioning is even attempted: the lookup step that finds the right
`AXUIElement` to move fails outright. **No `setPosition` call was ever
made**, so we have no data on whether repositioning itself would work —
the architecture is blocked one layer earlier than that.

## What we found, step by step

### ✅ Step 1 — Enumeration via `CGWindowListCopyWindowInfo`: works, but with a twist

`CGWindowListCopyWindowInfo` does see menu bar icon windows — roughly 30 of
them, each ~33px tall, sitting at `y=0`, narrow widths. (Our first filter
pass used `height <= 30` based on a guess and came back empty; real icons
are 33px tall, so we widened it to `<= 40` — see commit `273f48c`.)

The twist: **every single one of these ~30 windows reports
`owner=Control Center pid=1072`**, regardless of which app the icon visually
belongs to. Sample raw output:

```
[0] owner=Control Center pid=1072 bounds=(919.0, 0.0, 38.0, 33.0)
[1] owner=Control Center pid=1072 bounds=(1142.0, 0.0, 38.0, 33.0)
[3] owner=Control Center pid=1072 bounds=(1180.0, 0.0, 31.0, 33.0)
...(30 entries total, all owner=Control Center pid=1072)
```

This is a real architectural change from the assumption baked into the
classic technique (and into our spec/plan): on this OS, **menu bar icon
windows are no longer owned by their respective apps at the
`CGWindowList` level — they're centrally hosted by Control Center**.

### ❌ Step 2 — Locating the matching `AXUIElement`: fails

Given a target window's `CGWindowList` bounds (e.g.
`(919.0, 0.0, 38.0, 33.0)`), `findStatusItemElement(forPID:matchingBounds:)`
tries: `AXUIElementCreateApplication(1072)` → `kAXExtrasMenuBarAttribute` →
`kAXChildrenAttribute` → find a child whose `elementBounds` roughly matches.

Result: **`nil` every time**, reproducible across multiple chosen indices
(tested index 0, a `Window Server`-owned candidate, and index 2 — all fail
identically). Raw output:

```
Chosen target: Control Center at (919.0, 0.0, 38.0, 33.0)
Could not locate a matching AXUIElement for this icon. Record this as a FAIL for the AX-lookup step and stop here.
```

Because of this `nil`, the program exits before reaching
`currentPosition`/`setPosition` — **the move-out/move-back code paths were
never exercised**, and there is nothing to visually verify from this run.

### 🔍 Follow-up diagnostic — what does Control Center's AX tree actually contain?

To distinguish "wrong attribute path" (fixable) from "the data just isn't
there" (fatal), we wrote a throwaway diagnostic that walked Control
Center's AX tree from every plausible root (`kAXWindowsAttribute`,
`kAXExtrasMenuBarAttribute`, `kAXMenuBarAttribute`, `kAXChildrenAttribute`)
to depth 5. Findings:

- `kAXWindowsAttribute` and `kAXMenuBarAttribute` on the Control Center
  application element return **nothing**.
- `kAXExtrasMenuBarAttribute` and `kAXChildrenAttribute` both lead to the
  same single `AXMenuBar` element (bounds `(0.0, 934.0, 127.0, 22.0)` — note
  the `y=934`, an entirely different coordinate frame than `CGWindowList`'s
  `y=0`). It has exactly **15 children**, all `role=AXMenuBarItem
  subrole=AXMenuExtra`:
  - **6 named system items** with real identifiers/descriptions/geometry —
    `com.apple.menuextra.{battery,bluetooth,clock,sound,wifi,controlcenter}`
    — e.g. `wifi` at `(1112.0, 5.5, 22.0, 22.0)`.
  - **9 anonymous placeholder items**: zero size `(0,0)`, no description, no
    identifier, `AXEnabled = 0`, no children — essentially inert slots with
    no identifying data.
- The tree is flat (depth 2: app → menu bar → 15 items); no leaf item has
  further children (`kAXChildrenAttribute` returns
  `kAXErrorAttributeUnsupported` for all of them).
- **No element anywhere in this tree — named or anonymous — has bounds
  anywhere near the `CGWindowList`-reported icon geometry**
  (`(919.0, 0.0, 38.0, 33.0)`). Even Apple's own menu extras (Wi-Fi,
  Bluetooth, etc.), which are visibly present as icons, don't show up at
  matching coordinates — their `AXMenuBar` container's own origin
  (`y=934`) implies the AX tree for the menu bar lives in a detached/
  secondary coordinate space that doesn't map 1:1 onto `CGWindowList`'s
  screen-space bounds.

## Why this matters

Two independent things changed from the assumptions the classic technique
(and Bartender/Hidden Bar's implementations) depend on:

1. **Ownership is centralized**: third-party menu bar icon windows are now
   reported as owned by Control Center (pid 1072) at the `CGWindowList`
   level, not by the app the icon visually represents. Any matching logic
   that starts from "ask the owning app for its extras menu bar" is
   targeting the wrong process.
2. **AX exposure is minimal and disconnected**: even when we go straight to
   the actual owner (Control Center), its accessibility tree only exposes a
   short, mostly-anonymous list of menu extras in a coordinate space that
   doesn't correspond to the real on-screen geometry — there's no
   path we found that yields an addressable, positionable AX element per
   third-party icon.

Net effect: **the enumerate-and-reposition architecture this spike set out
to validate is not viable as designed on macOS Tahoe 26.5.** This isn't a
small tuning issue (like our height-filter miss, which was trivially
fixable) — it's a structural mismatch between how this OS exposes menu bar
icons and what the technique requires.

## What comes next

Per the spec's stated fallback: **the window-repositioning architecture
needs to be replaced with a different mechanism** before any further design
work on the full replacement app. Candidate directions worth exploring in a
future brainstorming session (not yet investigated, listed here only as
starting points):

- An app that **draws its own aggregated icon panel** rather than
  manipulating other apps' windows — would sidestep the AX/ownership
  problems entirely, at the cost of having to render/proxy other apps'
  icon content somehow (non-trivial — likely requires screen capture or
  similar compositing tricks, with its own permission and performance
  questions).
- Investigating whether **newer, officially-sanctioned menu bar
  customization surfaces** exist on this OS (the redesigned Control
  Center itself manages some menu extras — worth checking whether it
  exposes any user-facing or scriptable configuration that could be
  leveraged instead of fighting it).
- Re-examining whether **Screen Recording permission** unlocks additional
  `CGWindowList`/AX information we didn't have during this spike (we only
  used Accessibility permission; window names came back available, so this
  is a low-priority lead, but worth a quick check before ruling it out).

This spike has done its job: it gave us a fast, low-cost, conclusive signal
that saved us from designing and building a full app on top of a foundation
that doesn't hold up on this OS version.
