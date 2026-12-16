# Contextual fantasy cursors — 2026-12-16

- Replace the former cropped cursor sheet with native 32px pixel-art arrow, pointing hand, open grab and held hand. Retain the existing forbidden-drop cursor.
- Register cursors globally in CursorManager, including normal BaseButton hover and custom Mastery canvas nodes.
- Arena hover uses the same side-effect-free can_begin_reposition predicate as actual grabbing. No hero or blocked GUI: arrow. Eligible hero: open hand. Temporarily unavailable hero: clock.
- The 12 clock images are generated once at startup and selected using real-time ticks (100 ms per frame), independent of game speed. No enemy iteration, per-frame image generation, cursor overlay or new input interception.
- Drag/drop validation, cooldown, recovery, combat, persistence and balance remain unchanged.
- Verification required in Godot: normal/disabled buttons; eligible hero; cooldown and skill lock with stationary pointer; return to ready; dragging, forbidden drop, cancel, pause/modal and exit; Hero Lab and live run. Runtime validation is pending.
