class_name SunDoorRules
extends RefCounted
## Room 3 sun plates ('W') and stone doors ('M'), level JSON "doors" (README_LEVEL3 section 4).
##
## - A plate is pressed by the hero, the mirage or a boulder; never by scorpions or the old hero.
## - A boulder that comes to rest on a plate keeps it pressed for good (plates_latched). One only
##   rolling over it (pushed on in the same tick) does not.
## - A door is open while every one of its plates is pressed and the hero has the door's
##   `fragments`; a slammed door (SpikeWallRules) stays shut for good.
## - A closed door is solid (Terrain.SUN_DOOR). It does not close on a boulder standing in it; if it
##   closes on the hero he is pushed back to the cell he came from.
## Runs after the hero, the mirage and gravity, so it sees where everything is at the end of the tick.
## Events: sun_plate_pressed, sun_plate_released, sun_door_opened, sun_door_closed (all with cell).


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	if state.sun_plates.is_empty():
		return
	for plate in state.sun_plates:
		var obj := state.object_at(plate)
		if obj != null and obj.kind == SimTypes.Kind.BOULDER and obj.progress == 0:
			state.plates_latched[plate] = true
		var now := state.plates_latched.has(plate) or state.hero.cell == plate or state.mirage_cell == plate
		if now != state.plates_pressed.has(plate):
			if now:
				state.plates_pressed[plate] = true
			else:
				state.plates_pressed.erase(plate)
			events.append({ "type": "sun_plate_pressed" if now else "sun_plate_released", "cell": plate })
	for i in state.sun_doors.size():
		var cell: Vector2i = state.sun_doors[i]["cell"]
		var want := should_open(state, i)
		var open := state.get_terrain(cell) != SimTypes.Terrain.SUN_DOOR
		if want and not open:
			state.set_terrain(cell, SimTypes.Terrain.NONE)
			events.append({ "type": "sun_door_opened", "cell": cell })
		elif not want and open:
			close(state, i, events)


## The door's plates are all pressed, the hero has its fragments, and it has not been slammed.
static func should_open(state: SimState, door: int) -> bool:
	return not state.doors_slammed.has(door) and plates_ready(state, door) \
		and state.diamonds_collected >= int(state.sun_doors[door].get("fragments", 0))


static func plates_ready(state: SimState, door: int) -> bool:
	for plate: Vector2i in state.sun_doors[door]["plates"]:
		if not state.plates_pressed.has(plate):
			return false
	return true


## Index of the door at `cell`, or -1.
static func door_at(state: SimState, cell: Vector2i) -> int:
	for i in state.sun_doors.size():
		if state.sun_doors[i]["cell"] == cell:
			return i
	return -1


## Fragments the hero still needs before the door at `cell` moves (0 = enough).
static func fragments_missing(state: SimState, door: int) -> int:
	return maxi(int(state.sun_doors[door].get("fragments", 0)) - state.diamonds_collected, 0)


## Shuts door `door` unless a boulder stands in it; the hero in the doorway goes back where he came from.
static func close(state: SimState, door: int, events: Array[Dictionary]) -> void:
	var cell: Vector2i = state.sun_doors[door]["cell"]
	if state.object_at(cell) != null:
		return
	var hero := state.hero
	if hero.cell == cell:
		var back := cell - (hero.dir if hero.dir != Vector2i.ZERO else SimTypes.UP)
		events.append({ "type": "hero_moved", "from": cell, "to": back })
		hero.cell = back
		hero.progress = 0
		hero.buffered = Vector2i.ZERO
	state.set_terrain(cell, SimTypes.Terrain.SUN_DOOR)
	events.append({ "type": "sun_door_closed", "cell": cell })
