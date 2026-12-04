class_name FriendRules
extends RefCounted
## The friendly snake of room 1 (Developer guide section 6). Runs after the hero each tick and
## reads the hero's events of the same tick.
##
## TRAPPED  until the hero cuts a bush next to it (friend_freed).
## FOLLOW   walks the cells the hero left, staying 1-2 cells behind.
## CRACK    the hero reaches the trigger cell under the crack: the snake slips into the crack
##          (hidden for CRACK_TICKS).
## DOOR     it appears on the inner side and pulls the stone door open (DOOR_TICKS), then the
##          door cell becomes floor (door_opened).
## WAIT     waits until the hero leaves the door cell upwards: the door slams shut behind him,
##          the water starts (escape_started).
## GUIDE    walks the guide path one step at a time, at most 2 cells ahead of the hero, and cuts
##          the bushes on it (friend_cut).
## REVEAL   at the end of the path it bites the hidden wall (REVEAL_TICKS): the hidden chest
##          appears (hidden_chest_revealed). Then IDLE.

const C := preload("res://scripts/autoload/consts.gd")
const CRACK_TICKS := 10   # 0.5 s
const DOOR_TICKS := 12    # 0.6 s
const REVEAL_TICKS := 10  # 0.5 s
## The snake walks at most this many path cells ahead of the hero.
const GUIDE_LEAD := 2


static func tick(state: SimState, events: Array[Dictionary]) -> void:
	var f := state.friend
	if not f.is_active() or state.hero_dead:
		return
	if f.progress > 0:
		f.progress -= 1
	match f.state:
		SimFriend.State.TRAPPED:
			for e in events:
				if e["type"] == "dirt_cut" and _touching(e["cell"], f.cell):
					f.state = SimFriend.State.FOLLOW
					events.append({ "type": "friend_freed", "cell": f.cell })
					break
		SimFriend.State.FOLLOW:
			_follow(state, f, events)
		SimFriend.State.CRACK:
			f.timer -= 1
			if f.timer <= 0:
				f.state = SimFriend.State.DOOR
				f.cell = state.friend_inside
				f.dir = state.friend_door - state.friend_inside
				f.timer = DOOR_TICKS
				events.append({ "type": "door_opening", "cell": state.friend_door })
		SimFriend.State.DOOR:
			f.timer -= 1
			if f.timer <= 0:
				state.set_terrain(state.friend_door, SimTypes.Terrain.NONE)
				f.state = SimFriend.State.WAIT
				events.append({ "type": "door_opened", "cell": state.friend_door })
		SimFriend.State.WAIT:
			for e in events:
				if e["type"] == "hero_moved" and e["from"] == state.friend_door and (e["to"] as Vector2i).y < state.friend_door.y:
					state.set_terrain(state.friend_door, SimTypes.Terrain.DOOR)
					state.water_running = state.water_zone.has_area()
					f.state = SimFriend.State.GUIDE
					f.path_index = -1
					f.hero_index = -1
					events.append({ "type": "door_slammed", "cell": state.friend_door })
					events.append({ "type": "escape_started", "cell": state.hero.cell })
					break
		SimFriend.State.GUIDE:
			_guide(state, f, events)
		SimFriend.State.REVEAL:
			f.timer -= 1
			if f.timer <= 0:
				var chest := state.object_at(state.friend_reveal)
				if chest != null and HeroRules.is_chest_hidden(chest):
					chest.data.erase("hidden")
					events.append({ "type": "hidden_chest_revealed", "cell": chest.cell })
				f.state = SimFriend.State.IDLE
				f.dir = state.friend_reveal - f.cell


static func _follow(state: SimState, f: SimFriend, events: Array[Dictionary]) -> void:
	for e in events:
		if e["type"] == "hero_moved":
			f.trail.append(e["from"])
	if f.progress > 0:
		return
	var hero := state.hero
	if hero.cell == state.friend_trigger and hero.progress == 0:
		f.state = SimFriend.State.CRACK
		f.dir = state.friend_crack - f.cell if (state.friend_crack - f.cell).length_squared() == 1 else Vector2i.UP
		f.cell = state.friend_crack
		f.timer = CRACK_TICKS
		f.trail.clear()
		events.append({ "type": "friend_crack", "cell": state.friend_crack })
		return
	while not f.trail.is_empty() and f.trail[0] == f.cell:
		f.trail.pop_front()
	if f.trail.size() >= 2:  # keep at least one cell between the snake and the hero
		_step(f, f.trail.pop_front())


static func _guide(state: SimState, f: SimFriend, events: Array[Dictionary]) -> void:
	var path := state.friend_path
	var idx := path.find(state.hero.cell)
	if idx > f.hero_index:
		f.hero_index = idx
	if f.progress > 0:
		return
	if f.path_index >= path.size() - 1:
		f.state = SimFriend.State.REVEAL
		f.timer = REVEAL_TICKS
		f.dir = state.friend_reveal - f.cell
		events.append({ "type": "friend_bite", "cell": state.friend_reveal })
		return
	if f.path_index + 1 - f.hero_index > GUIDE_LEAD:
		return  # wait for the hero
	f.path_index += 1
	var next := path[f.path_index]
	_step(f, next)
	if state.get_terrain(next) == SimTypes.Terrain.DIRT:
		state.set_terrain(next, SimTypes.Terrain.NONE)
		events.append({ "type": "friend_cut", "cell": next })


static func _step(f: SimFriend, to: Vector2i) -> void:
	var d := to - f.cell
	f.dir = d if d.length_squared() == 1 else f.dir
	f.cell = to
	f.progress = C.STEP_TICKS if d.length_squared() == 1 else 0


static func _touching(a: Vector2i, b: Vector2i) -> bool:
	return (a - b).length_squared() == 1
