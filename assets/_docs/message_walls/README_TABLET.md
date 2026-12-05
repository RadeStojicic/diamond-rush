# Message tablet (bottom of the screen)

Replaces the plain text strip at the bottom. Looks like an old carved stone tablet.

Files:
- message_tablet_920x112.png: the tablet, ready to use (920 x 112).
- message_tablet_9slice.png: same style for a NinePatchRect if you want a different width (patch margins 24 px left/right, 20 px top/bottom).
- msg_icon_snake / warning / note / fragment.png (32 x 32): small icon left of the text, by message type.

Layout (CanvasLayer, screen space 1280 x 720):
- Tablet centred at x = 640, bottom edge 16 px above the screen bottom (top-left at (180, 592)).
- Icon at (224, 632). Text label from x = 272, vertically centred, max width 760, pixel font, size 18-22, colour #ECE2C4 with a 2 px dark outline (#1E1812). Long texts wrap to 2 lines.

Behaviour:
- show_message(text, icon) slides the tablet up from below the screen (0.25 s), the text types in letter by letter (40 letters/s, soft stone "tick" sound), stays 3.5 s (or until the player presses a key), then the tablet slides down (0.25 s).
- New messages wait in a queue; never two at once.
- The tablet is hidden when there is no message, so it never covers the level for long.
- Use it for: message walls (instead of bubbles), snake lines, hints and warnings, fragment pickups ("Fragment 5 / 15"), the gate hint.
