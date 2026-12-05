# LOST FRAGMENT – World 2 ending: the old hero thaws

All sprites are 96 × 96 px (except `ice_shard`, 24 × 24). Put them in `res://art/ice/`.
Watch `preview_thaw.gif` first: it shows the whole thaw.

## What happens

At the end of world 2 (ice), the hero finds the **old hero frozen in a block of ice** next to the exit gate.
When the hero comes back from the main chest with the **red key diamond**, the warmth of the diamond melts the ice.
The old hero wakes up, still **grey** (he gets his colors only at the sun altar in world 3), and from now on he
**follows the hero**: out of the ice temple and through all of world 3.

Short version: *escape with the red diamond → the ice melts → the old hero wakes up → both walk out → he follows
the hero through world 3 → he gets his colors at the sun altar.*

## Trigger and setup

Coordinates are from `world2.map` (x, y), row 0 at the top.

| Thing | Map | Position | Notes |
| --- | --- | --- | --- |
| Old hero in ice | `H` | (13, 2) | solid 1 × 1 tile, sprite `old_hero_in_ice` (new, grey hero inside the ice) |
| Ice message | `N` | (15, 1) | tablet *"So cold..."* when touched before the diamond |
| Exit gate | row 0 | (17, 0)–(18, 0) | stays **closed** until the thaw is done |
| Trigger tiles | – | (12, 2), (14, 2), (13, 1), (13, 3) | any of them, only with `has_key_diamond == true` |

- **Before the red diamond:** touching the ice block only shows *"So cold..."*. Nothing melts.
- **After the red diamond:** the crack front stops when the hero enters the area x 13–18, y 1–4 (as now).
  Stepping onto a trigger tile starts the thaw. It fires once; save `old_hero_thawed = true`.

## Thaw cutscene (about 7 s, input locked)

| Step | Time | On screen | Sprites | Sound |
| --- | --- | --- | --- | --- |
| 1 | 0.0 s | Input locked, hero turns to the ice. Shake and falling ice stop. | – | music fades out (1 s) |
| 2 | 0.5 s | Red diamond rises from the HUD and floats above the hero, glowing. | `diamond_red_big_shine_1..4` (you have them) | low warm hum |
| 3 | 1.0 s | Warm red-orange light grows around the diamond and the ice (radius 0 → 2 tiles in 1 s). | `PointLight2D` or radial texture, `Color(1, 0.55, 0.3)` | hum louder |
| 4 | 2.0 s | The ice melts, water drops, a puddle grows. | `old_hero_ice_melt_1..4`, 0.4 s each | dripping, soft cracks |
| 5 | 3.6 s | The rest of the ice breaks: 6–8 `ice_shard` fly out and fade (0.4 s). | `ice_shard` | ice shatter |
| 6 | 4.0 s | Old hero shivers: 4 swaps in 0.8 s. | `old_hero_shiver_1/2` | – |
| 7 | 4.8 s | He looks at the hero. Tablet: *"You found me... Is it warm where you are going?"* | `old_hero_grey_idle_1/2` | tablet sound |
| 8 | 6.3 s | Diamond flies back to the HUD, light fades (0.5 s), exit gate opens. | `ice_temple_gate_open` (you have it) | gate rumble |
| 9 | 7.0 s | Walking out (below). | – | quiet jingle |

Times are a starting point; tune them in testing.

## Walking out (about 5 s, input still locked)

1. The hero auto-walks: (14, 2) → (15, 2) → (16, 2) → (17, 2) → (17, 1) → (17, 0).
2. The old hero follows **one tile behind** on the same tiles (`old_hero_grey_walk_1..4`, 0.12 s per frame).
3. At the gate both stop for 0.5 s; the old hero looks back at the temple once (flip, 0.3 s, flip back).
4. Both walk out of the screen. Fade to white (1 s), world complete screen (red diamond in its slot), then world 3.

## The old hero follows through world 3

- On world 3 load, tablet: *"I'm coming with you. I want to see the light."*
- He follows **one tile behind**, grey: idle `old_hero_grey_idle_1/2`, walk `old_hero_grey_walk_1..4`
  (flip horizontally when walking left).
- Follower only: no collision, no lives, cannot be hurt. Boulders, cacti, scorpions and the spiked walls ignore him.
- He **never presses sun plates** (otherwise he would open doors one step after the hero and break the mirage
  puzzle). The mirage must look different: see-through and shimmering; the old hero is solid and grey.
- Each time the hero enters a new tile, the old hero moves to the tile the hero just left. If that tile is blocked
  (a door closed, a boulder fell in), he jumps to the hero's previous tile with a 0.2 s fade. He never gets stuck.
- On death rewind or undo he goes back with the hero (store his tile in the same snapshot).
- At the sun altar he walks in with the hero, steps into the sunbeam and gets his colors there
  (world 3 guide, "Old hero gets his colors").

## Code sketch

```gdscript
# world2.gd
const TRIGGER := [Vector2i(12, 2), Vector2i(14, 2), Vector2i(13, 1), Vector2i(13, 3)]
var thawed := false

func _on_hero_moved(cell: Vector2i) -> void:
	if thawed or not GameState.has_key_diamond:
		return
	if cell in TRIGGER:
		thawed = true
		GameState.old_hero_thawed = true
		await play_thaw_cutscene()    # steps 1-9, one await per step
		await walk_out_together()      # hero path + old hero one tile behind
		Levels.load_world(3)

# follower.gd (world 3)
var prev_cell: Vector2i
func on_hero_entered(new_cell: Vector2i, old_cell: Vector2i) -> void:
	if level.is_blocked(old_cell):
		await fade_jump_to(old_cell)   # 0.2 s
	else:
		walk_to(old_cell)
```

## Files in this zip

| File | What |
| --- | --- |
| `old_hero_in_ice.png` | grey old hero inside the ice block (replaces the old blue one) |
| `old_hero_ice_melt_1..4.png` | ice melting, puddle growing |
| `ice_shard.png` | 24 × 24 piece of ice for the break |
| `old_hero_shiver_1/2.png` | grey old hero shivering |
| `old_hero_grey_idle_1/2.png` | grey idle (after the thaw, world 3) |
| `old_hero_grey_walk_1..4.png` | grey walk (walking out, following in world 3) |
| `preview_thaw.gif` | preview of the whole thaw |

Already in earlier packs: `diamond_red_big_shine_1..4`, `ice_temple_gate_open`.

## Checklist

- [ ] Touching the ice before the red diamond only shows "So cold..."
- [ ] With the red diamond, any trigger tile starts the thaw, once
- [ ] Input locked from the trigger until world 3 loads
- [ ] Exit gate closed until step 8
- [ ] Old hero is grey in the ice, while thawing, walking out and in world 3
- [ ] In world 3 he follows one tile behind, never presses plates, jumps through closed doors
- [ ] Death rewind and undo move him back with the hero
- [ ] Red diamond is in the HUD slot on the world complete screen
