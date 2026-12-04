# UI pictures (Developer B)

Menus, HUD and shop. The game is laid out at **1280×720**. Draw at **2×** (2560×1440 canvas)
so it stays sharp on big screens; the game scales it down.

| File | What | Size (at 2×) |
| --- | --- | --- |
| `logo.png` | game logo on the title screen (transparent) | about 1200×400 |
| `title_bg.png` | optional title background (otherwise level 1 shows behind the menu) | 3440×2160 (covers 16:10 to 21:9) |
| `button.png`, `button_hover.png`, `button_pressed.png` | menu button (stretchable: keep the middle plain) | about 600×96 |
| `panel.png` | menu / shop panel background (stretchable, plain middle) | about 256×256 |
| `message_panel.png` | "carved in stone" wall-message panel (stretchable) | about 256×96 |
| `diamond_icon.png` | diamond icon in the HUD | 96×96 |
| `shop_card.png` | skin card background in the shop | 440×600 |

- Transparent PNG.
- "Stretchable" means the corners stay as drawn and the middle stretches: keep borders
  in the outer 24 px and the middle plain.
- Missing files are fine: the grey placeholder UI is used until they arrive.
