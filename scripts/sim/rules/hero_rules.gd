class_name HeroRules
extends RefCounted
## Hero movement: turning in place, walking, blocking, cutting vines (Plan A block 1 and 2.1).
##
## - 4 directions, no gravity. A new step starts only when the previous one is finished.
## - A new direction turns the hero and starts the step in the same tick, standing or walking:
##   no turn-in-place pause (left <-> right and up <-> down are immediate).
## - Pressing the opposite direction in the middle of a step turns the hero around on the spot: he
##   glides back from where he is, without first reaching the centre of the cell (can_turn_back).
## - Holding a key walks without a pause between cells.
## - One move pressed while busy is remembered and used next (it wins over the held key once).
## - Walls, objects and a closed exit block: the hero only turns to face them.
## - Vines can be entered; they disappear one tick after the hero enters (dirt_cut).
## - Entering a diamond collects it; the last diamond opens every exit (exit_opened).
## - Finishing a step on an open exit completes the level; the hero takes no more input.
## - The big diamond blocks until every diamond is collected; finishing a step on it ends the
##   game (final_diamond_touched) and the hero takes no more input.
## - Boulders can be pushed left/right after a short charge (see _push_attempt).
## - The hero can walk onto a chest (not one still hidden in the wall); finishing the step on a
##   closed chest opens it (chest_opened): a gold chest gives GOLD_CHEST_DIAMONDS, a blue chest the
##   room's main diamond, a heart chest a life (heart_found). The chest stays in its cell, solid for everything except the hero.
## - Message blocks ('N') can be walked onto; boulders rest on them (and on chests), never on the
##   hero standing there.
## - Room 2: thin ice is a solid block. The first touch cracks it; pushing into it for
##   ICE_BREAK_TICKS (holding, or a few taps; the crack stays between them) shatters it
##   (thin_ice_broken) and the hero walks into the open cell.
##   The escape path can be walked onto; the frozen old hero blocks him. Walking into a hole of the
##   broken ice is a death at once (cause "fall").
## - Walking into a secret wall opens the whole connected passage (secret_found).
## - Finishing a step on an R/L block inside a chamber requests a rotation (RotationRules);
##   the hero takes no input until it is done.
## - Room 3: walking into a cactus costs a heart (hero_bitten, cause "cactus") and he stays where he
##   is; held against it, it hurts again after CACTUS_HURT_TICKS. Walking into a closed sun door
##   tells the controller what it still needs (sun_door_locked).

## Constants come from the script, not the Consts autoload node (the sim never touches nodes).
const C := preload("res://scripts/autoload/consts.gd")
## Pressing into thin ice this long (0.3 s) shatters it; the crack grows through CRACK_STAGES pictures.
const ICE_BREAK_TICKS := 6
const CRACK_STAGES := 3
## A cactus can hurt the hero once every 1.5 s.
const CACTUS_HURT_TICKS := 30


static func tick(state: SimState, input: SimInput, events: Array[Dictionary]) -> void:
	var hero := state.hero
	if state.hero_dead:
		return
	if state.cactus_hurt > 0:
		state.cactus_hurt -= 1
	_apply_pending_cut(state, events)
	if state.rot_chamber >= 0:
		# Waiting for a chamber rotation: no input (RotationRules).
		hero.buffered = Vector2i.ZERO
		hero.push_charge = C.PUSH_CHARGE_TICKS
		return

	if input.pressed != Vector2i.ZERO:
		hero.buffered = input.pressed

	var want_now := input.pressed if input.pressed != Vector2i.ZERO else input.dir
	if hero.progress > 0 and want_now == -hero.dir and can_turn_back(state):
		_turn_back(state, events)

	if hero.progress > 0:
		hero.progress -= 1
		if hero.progress > 0:
			return
		var under := state.object_at(hero.cell)
		if under != null and is_chest(under.kind) and not is_chest_open(under) and not is_chest_hidden(under):
			# Standing on a closed chest opens it, and he stops right there even with the key held:
			# the reward is lifted over his head on the chest, not one cell further on.
			open_chest(state, under, events)
			hero.buffered = Vector2i.ZERO
			return
		if under != null and under.kind == SimTypes.Kind.BIG_DIAMOND and not state.completed:
			# Reached the big diamond: the game's end (room 3 has no exit). No more input.
			state.completed = true
			events.append({ "type": "final_diamond_touched" })
		elif state.exit_open and state.get_floor(hero.cell) == SimTypes.Floor.EXIT and not state.completed:
			state.completed = true
			events.append({ "type": "room_completed" })
		elif RotationRules.try_request(state):
			hero.buffered = Vector2i.ZERO
			return

	if state.completed:
		return

	if hero.turn_ticks > 0:
		hero.turn_ticks -= 1
		if hero.turn_ticks > 0:
			return

	var want := hero.buffered if hero.buffered != Vector2i.ZERO else input.dir
	hero.buffered = Vector2i.ZERO
	if want == Vector2i.ZERO:
		hero.push_charge = C.PUSH_CHARGE_TICKS  # an idle tick restores the wait
		return

	if want != hero.facing:
		hero.facing = want  # and walk on right away, no turn-in-place pause
		hero.push_charge = C.PUSH_CHARGE_TICKS
		events.append({ "type": "hero_turned", "dir": want })

	var to := hero.cell + want
	var target := state.object_at(to)
	if target != null and target.kind == SimTypes.Kind.BOULDER:
		_push_attempt(state, target, want, events)
		return
	hero.push_charge = C.PUSH_CHARGE_TICKS
	if target != null and target.kind == SimTypes.Kind.CACTUS:
		if state.cactus_hurt == 0:
			state.cactus_hurt = CACTUS_HURT_TICKS
			events.append({ "type": "hero_bitten", "cell": to, "cause": "cactus" })
		return
	if target == null and is_thin_ice(state, to) and not _break_attempt(state, to, input.pressed == want, events):
		return
	if target == null and state.in_bounds(to) and state.get_terrain(to) == SimTypes.Terrain.ICE_HOLE:
		_fall_into_hole(state, to, want, events)
		return
	if can_enter(state, to):
		_start_step(state, to, want, events)
	elif state.in_bounds(to) and state.get_floor(to) == SimTypes.Floor.EXIT and not state.exit_open and target == null:
		# Walking into the closed gate: the controller shows what is still missing.
		events.append({ "type": "exit_locked", "cell": to })
	elif state.in_bounds(to) and state.get_terrain(to) == SimTypes.Terrain.SUN_DOOR and input.pressed == want:
		# A fresh press against a closed sun door: the controller says what it still needs.
		events.append({ "type": "sun_door_locked", "cell": to })


## One tick of pushing against a boulder (Plan A 3.2). Horizontal only; the cell behind it must be
## open for objects (or hold an enemy, see below) and the boulder at rest. The charge counts down
## while pushing and the boulder moves on the PUSH_CHARGE_TICKS-th attempt in a row; it stays empty
## while the key is held, so the next pushes need no wait. Boulder and hero move in the same tick.
## A snake, an ice bat or a scorpion behind the boulder is crushed by the push, as by a falling
## boulder (same events), and the boulder slides into its cell. A cactus is not an enemy: it stays.
static func _push_attempt(state: SimState, boulder: SimObject, dir: Vector2i, events: Array[Dictionary]) -> void:
	var hero := state.hero
	var behind := boulder.cell + dir
	var enemy := _pushed_onto_enemy(state, behind)
	if dir.y != 0 or boulder.progress > 0 or (enemy == null and not GravityRules.is_open(state, behind)):
		hero.push_charge = C.PUSH_CHARGE_TICKS
		return
	hero.push_charge = maxi(hero.push_charge - 1, 0)
	hero.pushing = true  # shows the push animation while charging
	if hero.push_charge > 0:
		return
	if enemy != null:
		crush_enemy(state, enemy, dir, events)
	var from := boulder.cell
	state.move_object(boulder, behind)
	boulder.dir = dir
	boulder.progress = C.STEP_TICKS
	boulder.fall_count = 0  # pushed, not falling: falls only once the slide ends with nothing below
	boulder.wobble = 0
	boulder.roll_dir = 0
	boulder.moved_this_tick = true
	events.append({ "type": "boulder_pushed", "from": from, "to": behind })
	_start_step(state, from, dir, events)
	hero.pushing = true


## The enemy a pushed boulder would crush at `cell`: a snake, an ice bat or a scorpion standing on
## open ground there (not one in a wall gap the boulder could not enter anyway). Null otherwise.
static func _pushed_onto_enemy(state: SimState, cell: Vector2i) -> SimObject:
	var obj := state.object_at(cell)
	if obj == null or not (obj.kind in [SimTypes.Kind.SNAKE, SimTypes.Kind.BAT, SimTypes.Kind.SCORPION]):
		return null
	# the same ground a boulder may slide onto (GravityRules.is_open), only with the enemy on it
	var ground_ok := state.get_terrain(cell) == SimTypes.Terrain.NONE and state.get_floor(cell) != SimTypes.Floor.EXIT
	return obj if ground_ok else null


## Removes an enemy crushed by a boulder (falling: `dir` DOWN, pushed: the push direction) with its
## death event; "dir" (where the hit came from) and "left" (which way it faced) are for the effect.
static func crush_enemy(state: SimState, enemy: SimObject, dir: Vector2i, events: Array[Dictionary]) -> void:
	match enemy.kind:
		SimTypes.Kind.BAT:
			BatRules.kill(state, enemy, events)
		SimTypes.Kind.SCORPION:
			state.remove_object(enemy)
			events.append({ "type": "scorpion_killed", "cell": enemy.cell, "left": enemy.dir.x < 0, "dir": dir })
		_:
			state.remove_object(enemy)
			events.append({ "type": "snake_killed", "cell": enemy.cell, "left": enemy.dir.x < 0, "dir": dir })


## Whether the hero may step into `cell`: not a wall, not a closed exit, and no object except a
## diamond (which is collected), a chest that is not hidden, or the big diamond once every diamond
## is collected. Message blocks are fine.
static func can_enter(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell):
		return false
	var terrain := state.get_terrain(cell)
	if terrain == SimTypes.Terrain.WALL or terrain == SimTypes.Terrain.CRACK or terrain == SimTypes.Terrain.DOOR \
			or terrain == SimTypes.Terrain.FROZEN or terrain == SimTypes.Terrain.ICE_HOLE or terrain == SimTypes.Terrain.SUN_DOOR 			or is_thin_ice(state, cell):
		return false
	if state.get_floor(cell) == SimTypes.Floor.EXIT and not state.exit_open:
		return false
	var obj := state.object_at(cell)
	if obj == null or obj.kind == SimTypes.Kind.DIAMOND:
		return true
	if is_chest(obj.kind):
		return not is_chest_hidden(obj)
	return obj.kind == SimTypes.Kind.BIG_DIAMOND and state.diamonds_collected >= state.diamonds_total


## The hero stands on something that holds objects up (a chest, a message block): a boulder above
## rests on that, not on him (no holding, no crushing). Thin ice under him is no such support.
static func stands_on_support(state: SimState) -> bool:
	var terrain := state.get_terrain(state.hero.cell)
	return (terrain != SimTypes.Terrain.NONE and not is_ice_floor(terrain)) or state.object_at(state.hero.cell) != null


## Ice the hero walks on (room 2 escape path): holds objects up, but not over the hero.
static func is_ice_floor(terrain: SimTypes.Terrain) -> bool:
	return terrain == SimTypes.Terrain.ESCAPE_ICE


## An unbroken thin-ice block (cracked or not).
static func is_thin_ice(state: SimState, cell: Vector2i) -> bool:
	if not state.in_bounds(cell):
		return false
	var terrain := state.get_terrain(cell)
	return terrain == SimTypes.Terrain.THIN_ICE or terrain == SimTypes.Terrain.THIN_ICE_CRACKED


## How far the thin ice at `cell` is cracked: 0 whole (or not thin ice), then 1..CRACK_STAGES as
## the breaking done there (SimState.ice_damage) grows. The renderer picks the picture.
static func crack_stage(state: SimState, cell: Vector2i) -> int:
	if not state.in_bounds(cell) or state.get_terrain(cell) != SimTypes.Terrain.THIN_ICE_CRACKED:
		return 0
	var done: int = state.ice_damage.get(cell, 0)
	return clampi((done * CRACK_STAGES + ICE_BREAK_TICKS - 1) / ICE_BREAK_TICKS, 1, CRACK_STAGES)


## One tick of pressing into thin ice: the first touch cracks it. Each tick adds one to the cell's
## ice_damage, a fresh press (a tap) a whole stage; at ICE_BREAK_TICKS it shatters. The damage stays
## when the hero lets go. Returns true when it broke this tick (the hero then walks in).
static func _break_attempt(state: SimState, cell: Vector2i, fresh: bool, events: Array[Dictionary]) -> bool:
	if state.get_terrain(cell) == SimTypes.Terrain.THIN_ICE:
		state.set_terrain(cell, SimTypes.Terrain.THIN_ICE_CRACKED)
		events.append({ "type": "thin_ice_cracked", "cell": cell })
	var done: int = state.ice_damage.get(cell, 0) + (ICE_BREAK_TICKS / CRACK_STAGES if fresh else 1)
	if done < ICE_BREAK_TICKS:
		state.ice_damage[cell] = done
		return false
	state.ice_damage.erase(cell)
	state.set_terrain(cell, SimTypes.Terrain.NONE)
	events.append({ "type": "thin_ice_broken", "cell": cell })
	return true

## Standing still under a resting boulder: count HOLD_TICKS (2 s), then the hero is crushed.
## Any step resets the count. Runs after the hero has moved this tick.
static func update_hold(state: SimState, events: Array[Dictionary]) -> void:
	var hero := state.hero
	if state.hero_dead or state.completed:
		return
	var above := state.object_at(hero.cell + SimTypes.UP)
	var held := hero.progress == 0 and above != null \
		and above.kind == SimTypes.Kind.BOULDER and above.progress == 0 and not stands_on_support(state)
	if not held:
		hero.hold_ticks = 0
		return
	hero.hold_ticks += 1
	if hero.hold_ticks >= C.HOLD_TICKS and not shield_blocks(state, above, events):
		kill_hero(state, "crushed", events)


## The shield (SimState.shield) takes a boulder that would crush the hero: the boulder shatters,
## the shield is gone, the hero lives (shield_saved). Returns false without a shield.
static func shield_blocks(state: SimState, boulder: SimObject, events: Array[Dictionary]) -> bool:
	if not state.shield:
		return false
	state.shield = false
	state.hero.hold_ticks = 0
	state.remove_object(boulder)
	events.append({ "type": "shield_saved", "cell": boulder.cell, "hero": state.hero.cell })
	return true


## Marks the hero dead; the sim freezes until the controller rewinds. Cause: "crushed" | "snake".
static func kill_hero(state: SimState, cause: String, events: Array[Dictionary]) -> void:
	if state.hero_dead:
		return
	state.hero_dead = true
	state.death_cause = cause
	events.append({ "type": "hero_died", "cause": cause })


## Removes a diamond, counts it and opens the exits after the last one.
## Shared with the gravity rules (a falling diamond that reaches the hero is collected too).
static func collect_diamond(state: SimState, diamond: SimObject, events: Array[Dictionary]) -> void:
	var cell := diamond.cell
	state.remove_object(diamond)
	_count_diamond(state, cell, events)


static func is_chest(kind: SimTypes.Kind) -> bool:
	return kind == SimTypes.Kind.CHEST_GOLD or kind == SimTypes.Kind.CHEST_BLUE


static func is_chest_open(chest: SimObject) -> bool:
	return chest.data.get("open", false)


## A gold chest still hidden in the wall (until the friend snake reveals it).
static func is_chest_hidden(chest: SimObject) -> bool:
	return chest.data.get("hidden", false)


## A heart chest (level JSON "heart_chests"): a gold chest with a life inside instead of fragments.
static func is_heart_chest(chest: SimObject) -> bool:
	return chest.data.get("heart", false)


## Opens a closed chest: a gold chest gives its fragments (one diamond_collected each), the blue
## main chest the key diamond (key_collected), a heart chest a life (heart_found; the controller
## counts lives and caps them at SimTypes.LIVES). A chest hidden in the wall does not open.
static func open_chest(state: SimState, chest: SimObject, events: Array[Dictionary]) -> void:
	if is_chest_open(chest) or is_chest_hidden(chest):
		return
	chest.data["open"] = true
	var heart := is_heart_chest(chest)
	var count := SimTypes.GOLD_CHEST_DIAMONDS if chest.kind == SimTypes.Kind.CHEST_GOLD else SimTypes.BLUE_CHEST_DIAMONDS
	if heart:
		count = 0
	events.append({ "type": "chest_opened", "cell": chest.cell, "kind": chest.kind, "diamonds": count, "heart": heart })
	for i in count:
		_count_diamond(state, chest.cell, events)
	if heart:
		events.append({ "type": "heart_found", "cell": chest.cell })
	if chest.kind == SimTypes.Kind.CHEST_BLUE:
		state.has_key = true
		events.append({ "type": "key_collected", "cell": chest.cell })
		update_exit(state, events)


## Opens every secret-wall cell connected to `cell` (4 directions) at once and uncovers the hidden
## room behind it. The event lists every cell that stops looking like rock.
static func reveal_secret(state: SimState, cell: Vector2i, events: Array[Dictionary]) -> void:
	var found: Array[Vector2i] = []
	var queue: Array[Vector2i] = [cell]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if not state.in_bounds(c):
			continue
		var secret := state.get_terrain(c) == SimTypes.Terrain.SECRET
		var hidden := state.is_hidden(c)
		if not secret and not hidden:
			continue
		if secret:
			state.set_terrain(c, SimTypes.Terrain.NONE)
		state.hidden[state.index(c)] = 0
		found.append(c)
		for d in SimTypes.DIRS:
			queue.append(c + d)
	if not found.is_empty():
		events.append({ "type": "secret_found", "cell": cell, "cells": found })


static func _count_diamond(state: SimState, cell: Vector2i, events: Array[Dictionary]) -> void:
	state.diamonds_collected += 1
	# "total" is what the HUD counts towards: the fragments the exit needs.
	events.append({ "type": "diamond_collected", "cell": cell,
		"collected": state.diamonds_collected, "total": state.needed() })
	update_exit(state, events)


## Opens every exit once the exit rule holds (fragments + key diamond).
static func update_exit(state: SimState, events: Array[Dictionary]) -> void:
	if state.exit_open or not state.exit_ready():
		return
	state.exit_open = true
	for i in state.floors.size():
		if state.floors[i] == SimTypes.Floor.EXIT:
			events.append({ "type": "exit_opened", "cell": state.cell_at(i) })


## Mid-step, the cell the hero is leaving can still be walked back into: not while pushing, and
## not if something has moved into it or is falling into it from above.
static func can_turn_back(state: SimState) -> bool:
	var hero := state.hero
	if hero.progress <= 0 or hero.pushing or hero.dir == Vector2i.ZERO:
		return false
	var back := hero.cell - hero.dir
	if not can_enter(state, back) or state.object_at(back) != null:
		return false
	var above := state.object_at(back + SimTypes.UP)
	return above == null or above.progress == 0  # a resting one is fine: he ends up holding it


## Reverses the current step: the hero's cell becomes the one he came from and the slide goes
## back from the same point (progress mirrored; the caller's tick then counts it down).
static func _turn_back(state: SimState, events: Array[Dictionary]) -> void:
	var hero := state.hero
	var from := hero.cell
	var to := hero.cell - hero.dir
	hero.dir = -hero.dir
	hero.facing = hero.dir
	hero.cell = to
	hero.progress = C.STEP_TICKS - hero.progress + 1
	hero.buffered = Vector2i.ZERO
	hero.on_rot_block_used = false
	events.append({ "type": "hero_turned", "dir": hero.dir })
	events.append({ "type": "hero_moved", "from": from, "to": to })


static func _start_step(state: SimState, to: Vector2i, dir: Vector2i, events: Array[Dictionary]) -> void:
	var hero := state.hero
	var from := hero.cell
	var diamond := state.object_at(to)
	hero.cell = to
	hero.dir = dir
	hero.progress = C.STEP_TICKS
	hero.pushing = false
	hero.on_rot_block_used = false  # stepping off a rotation block re-arms it
	events.append({ "type": "hero_moved", "from": from, "to": to })
	if diamond != null and diamond.kind == SimTypes.Kind.DIAMOND:
		collect_diamond(state, diamond, events)
	if state.get_terrain(to) == SimTypes.Terrain.SECRET:
		reveal_secret(state, to, events)
	if state.get_terrain(to) == SimTypes.Terrain.DIRT:
		hero.has_pending_cut = true
		hero.pending_cut = to


## Room 2: walking into a hole in the broken ice (deep water) is a death at once ("fall"): he is
## put straight into the hole, so the death is drawn there.
static func _fall_into_hole(state: SimState, to: Vector2i, dir: Vector2i, events: Array[Dictionary]) -> void:
	var hero := state.hero
	var from := hero.cell
	hero.cell = to
	hero.dir = dir
	hero.progress = 0
	hero.pushing = false
	events.append({ "type": "hero_moved", "from": from, "to": to })
	kill_hero(state, "fall", events)


static func _apply_pending_cut(state: SimState, events: Array[Dictionary]) -> void:
	var hero := state.hero
	if not hero.has_pending_cut:
		return
	hero.has_pending_cut = false
	if state.get_terrain(hero.pending_cut) == SimTypes.Terrain.DIRT:
		state.set_terrain(hero.pending_cut, SimTypes.Terrain.NONE)
		events.append({ "type": "dirt_cut", "cell": hero.pending_cut })

