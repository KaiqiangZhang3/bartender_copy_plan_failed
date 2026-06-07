# Project: Personal Bartender Replacement (macOS)

## What this is

A personal-use macOS menu bar utility that replaces Bartender: a custom
status bar toggle that collapses/expands other apps' menu bar icons,
plus configuration for which icons should be hidden by default. Not for
distribution — built for the owner's own machine only, so no sandboxing
or App Store constraints apply.

## Current stage

We are at the **spike stage**. Before designing the full app, we're
validating whether the only known technique for third-party menu bar icon
control — enumerating `NSStatusItem` windows via `CGWindowListCopyWindowInfo`
and repositioning them via the Accessibility API — still works on the
user's OS version, **macOS Tahoe 26.5** (a very recent release with a
redesigned menu bar). See:
`docs/superpowers/specs/2026-06-07-menubar-icon-spike-design.md`

If the spike passes, the next step is a full design + plan for the
replacement app. If it fails, the architecture needs to change (e.g., an
app that draws its own icon panel rather than moving other apps' windows).

## Key technical context

- No official Apple API exists for reordering/hiding other apps' menu bar
  icons. Bartender, Hidden Bar, and Vanilla all rely on the same
  undocumented window-repositioning trick.
- This trick requires the **Accessibility** permission (System Settings →
  Privacy & Security → Accessibility).
- System-owned menu bar items (Control Center, clock, Siri) are managed by
  `SystemUIServer`/`ControlCenter` and cannot be controlled by third-party
  code — out of scope by definition.
- The user has Swift/AppKit experience, so implementation should use
  native APIs (`NSStatusItem`, `AXUIElement`, `CGWindowListCopyWindowInfo`)
  rather than cross-platform frameworks.

## Conventions

- Conversation language: Chinese. Code, comments, and written files: English.
- Spec docs live in `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`.
