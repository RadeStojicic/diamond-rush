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
## The trap is not needed for the chest: when the hero brings the following snake near the hidden
## chest another way (SEEK_NEAR), it finds its way to the end of the guide path and bites it open.

const C := preload("res://scripts/autoload/consts.gd")
const CRACK_TICKS := 10   # 0.5 s
const DOOR_TICKS := 12    # 0.6 s
const REVEAL_TICKS := 10  # 0.5 s
## The snake walks at most this many path cells ahead of the hero.
const GUIDE_LEAD := 2
## FOLLOW: the hero this close (cells, up + across) to the hidden chest sends the snake to it.
const SEEK_NEAR := 3
## The snake only goes for the chest when its way there is at most this long (cells).
const SEEK_MAX := 24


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
	if not f.route.is_empty() or _hero_near_hidden_chest(state):
		if f.route.is_empty():
			f.route = route_to_chest(state, f.cell)
		if not f.route.is_empty():
			_seek(state, f, events)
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


## One step along the way to the hidden chest (cutting bushes like on the guide path); at its end
## the snake bites the wall (REVEAL).
static func _seek(state: SimState, f: SimFriend, events: Array[Dictionary]) -> void:
	var next: Vector2i = f.route.pop_front()
	if next != f.cell:
		_step(f, next)
		if state.get_terrain(next) == SimTypes.Terrain.DIRT:
			state.set_terrain(next, SimTypes.Terrain.NONE)
			events.append({ "type": "friend_cut", "cell": next })
		if f.route.is_empty():
			f.route.append(next)   # arrived: bite once this step is done
		return
	f.trail.clear()
	f.state = SimFriend.State.REVEAL
	f.timer = REVEAL_TICKS
	if _touching(state.friend_reveal, f.cell):
		f.dir = state.friend_reveal - f.cell
	events.append({ "type": "friend_bite", "cell": state.friend_reveal })


## The hidden chest is still hidden and the hero stands within SEEK_NEAR cells of it.
static func _hero_near_hidden_chest(state: SimState) -> bool:
	if state.friend_reveal.x < 0:
		return false
	var chest := state.object_at(state.friend_reveal)
	if chest == null or not HeroRules.is_chest_hidden(chest):
		return false
	var d := state.hero.cell - state.friend_reveal
	return absi(d.x) + absi(d.y) <= SEEK_NEAR


## Shortest way (cells after `from`, ending on the cell the snake bites from) over open ground and
## bushes, at most SEEK_MAX long; empty when there is none. The bite cell is the end of the guide path
## (or any open cell next to the chest).
static func route_to_chest(state: SimState, from: Vector2i) -> Array[Vector2i]:
	var goals: Array[Vector2i] = []
	if not state.friend_path.is_empty() and _touching(state.friend_path.back(), state.friend_reveal):
		goals.append(state.friend_path.back())
	else:
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			goals.append(state.friend_reveal + d)
	var came: Dictionary = { from: from }
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if goals.has(cell):
			var way: Array[Vector2i] = []
			while cell != from:
				way.push_front(cell)
				cell = came[cell]
			if way.is_empty():
				way.append(from)   # already there: bite at once
			return way if way.size() <= SEEK_MAX else ([] as Array[Vector2i])
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + d
			if came.has(next) or not state.in_bounds(next):
				continue
			var t := state.get_terrain(next)
			if t != SimTypes.Terrain.NONE and t != SimTypes.Terrain.DIRT:
				continue
			came[next] = cell
			queue.append(next)
	return []


static func _step(f: SimFriend, to: Vector2i) -> void:
	var d := to - f.cell
	f.dir = d if d.length_squared() == 1 else f.dir
	f.cell = to
	f.progress = C.STEP_TICKS if d.length_squared() == 1 else 0


static func _touching(a: Vector2i, b: Vector2i) -> bool:
	return (a - b).length_squared() == 1
