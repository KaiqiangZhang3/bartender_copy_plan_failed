# Spike: Menu Bar Icon Enumeration & Repositioning Feasibility

## Background

The long-term goal is a personal-use macOS app that replaces Bartender: a
custom status bar item that toggles a collapsed/expanded view of other apps'
menu bar icons (matching the user's current Bartender setup — a "•••" toggle
that reveals hidden icons in a floating row).

The only known technique for third-party menu bar icon management (used by
Bartender, Hidden Bar, Vanilla) is **window repositioning**: enumerate other
apps' `NSStatusItem` windows via `CGWindowListCopyWindowInfo`, then move them
on/off screen using the Accessibility API (`AXUIElementSetAttributeValue` with
`kAXPositionAttribute`). There is no official Apple API for this.

The user is on **macOS Tahoe 26.5**, a very recent release with a redesigned
menu bar ("Liquid Glass"). There is little to no community documentation on
whether the window-repositioning technique still works on this OS version.
Before investing in a full design, we need to confirm the core mechanism
still works here — if it doesn't, the whole architecture needs to change.

## Goal

Answer one question with minimal code: **on macOS Tahoe 26.5, can we
enumerate another app's menu bar icon window via `CGWindowListCopyWindowInfo`
and move it off-screen and back via the Accessibility API, with the icon
remaining functional afterward?**

## Approach

Build a minimal command-line tool (or bare-bones menu bar app, whichever is
faster to iterate on) that performs three steps in sequence:

1. **Enumerate**: Call `CGWindowListCopyWindowInfo` and filter for windows in
   the menu bar status item layer. Print each match's owning app (bundle ID
   / process name), window ID, and frame (position + size). This confirms
   whether third-party menu bar icons are visible to this API at all on this
   OS version.

2. **Move off-screen**: Pick one third-party icon from the enumerated list
   (any commonly-present app icon works). Use the Accessibility API to read
   its `AXPosition` and overwrite it with a coordinate well outside the
   visible screen bounds (e.g., current x + a large offset). Visually confirm
   the icon disappears from the menu bar.

3. **Move back**: Restore the original coordinate. Visually and functionally
   confirm the icon reappears in its original spot and still responds
   normally to clicks (its menu opens, etc.) — i.e., the app wasn't left in a
   broken state.

## Pass/Fail Criteria

- **Pass**: All three steps succeed — third-party icon windows are
  enumerable, movable off-screen, and restorable without breaking the
  target app's behavior. → Proceed to design the full replacement app using
  the window-repositioning architecture.
- **Fail**: Either enumeration finds no third-party icon windows, or moving
  a window causes the icon to misbehave (unresponsive, crashes, or the OS
  refuses the position change). → The window-repositioning approach is not
  viable on this OS version; we need to redesign around a different
  mechanism (e.g., an app that draws its own aggregated icon panel instead
  of manipulating other apps' windows).

## Explicit Non-Goals (for this spike)

- No UI polish, no persistent configuration, no click-to-toggle interaction.
- No handling of multiple icons, multiple displays, or menu bar auto-hide.
- Code quality and structure are secondary — this is throwaway validation
  code whose only job is to produce a clear pass/fail signal.

## Required Permissions

The test program will need **Accessibility** access, granted manually via
System Settings → Privacy & Security → Accessibility. This is unavoidable —
note it as a manual setup step in the implementation plan.

## What Comes Next

If this spike passes, we return to brainstorming to design the full
replacement app (status bar toggle button, icon manager, persisted
show/hide configuration per app) on top of the validated mechanism.

If it fails, we restart the design conversation around an alternative
mechanism before writing any further specs.
