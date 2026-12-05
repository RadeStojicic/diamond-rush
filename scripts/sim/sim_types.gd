class_name SimTypes
extends RefCounted
## Shared enums and constants of the pure simulation (no nodes, no signals).

## Kinds of things in the level. WALL and DIRT live in the terrain layer, the rest are SimObjects.
## The numeric value is what EventBus.object_landed(cell, kind) carries.
## New kinds are only ever appended (the numbers are part of the contract).
## ICICLE hangs in its cell without filling it (footprint 0: not in the grid, the hero and bats pass
## under it) until it falls (IcicleRules). BAT: the ice-room enemy, flies up and down (BatRules).
## Room 3 (tomb): CACTUS is solid, walking into it costs a heart, a falling boulder crushes it and
## falls on. SCORPION patrols like the room 1 snake (SnakeRules), a bit faster.
enum Kind { EMPTY, WALL, DIRT, BOULDER, DIAMOND, SNAKE, ICE, BIG_DIAMOND, CHEST_GOLD, CHEST_BLUE, ICICLE, BAT,
	CACTUS, SCORPION }

## Floor markings under the object layer.
enum Floor { NONE, ROT_CW, ROT_CCW, EXIT }

## Static terrain layer (drawn with a TileMapLayer, cheap to copy for undo).
## SECRET looks like a wall (with a faint crack) but the hero can walk into it; the whole
## connected passage then opens. Solid for everything else until it is found.
## CRACK: a wall with a snake-sized crack (only the friend snake passes). DOOR: a stone door,
## solid until the friend snake opens it (Developer guide room 1).
## MESSAGE: a block with paper or a sign ('N'). The hero can stand on it (its text pops up every
## time); for boulders, diamonds and snakes it is solid like a wall.
## Room 2 (ice): THIN_ICE can be walked over once: it cracks under the hero (THIN_ICE_CRACKED) and
## becomes an ICE_HOLE when he steps off. A hole blocks the hero and holds fragments up; a boulder or
## icicle falling into it fills it (floor again). Unbroken thin ice holds objects up like a floor.
## ESCAPE_ICE: the cracked path the escape front breaks after the red diamond (walkable until then).
## FROZEN: the old hero in an ice block, solid for everything.
## Room 3: SUN_DOOR is a closed stone door, solid for everything; it opens (NONE) while all its sun
## plates are pressed (SunDoorRules) and closes again when one is let go.
enum Terrain { NONE, WALL, DIRT, SECRET, CRACK, DOOR, MESSAGE, THIN_ICE, THIN_ICE_CRACKED, ICE_HOLE, ESCAPE_ICE, FROZEN,
	SUN_DOOR }

const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)
const DIRS: Array[Vector2i] = [UP, DOWN, LEFT, RIGHT]

const THEMES: Array[String] = ["jungle", "ice", "memory", "tomb"]
const DEFAULT_THEME := "jungle"

## Ticks the hero spends turning in place before it can walk (Plan A: 3).
const HERO_TURN_TICKS := 3

## Ticks an object wobbles before it rolls off a round object (Plan A: 3-4).
const ROLL_WOBBLE_TICKS := 4

## Direction a snake starts patrolling in (and after a chamber rotation).
const SNAKE_START_DIR := Vector2i(-1, 0)
## Ice bats fly up and down, starting downwards.
const BAT_START_DIR := Vector2i(0, 1)
## Scorpions start walking right (room 3 guide).
const SCORPION_START_DIR := Vector2i(1, 0)

## Side length of the ice block (always 2×2, contract 7.5).
const ICE_SIZE := 2

## Diamonds inside a gold chest (counted in diamonds_total from the start).
const GOLD_CHEST_DIAMONDS := 3
## A blue chest (main chest) holds the room's key diamond: not a fragment, it sets SimState.has_key.
const BLUE_CHEST_DIAMONDS := 0
## Hero lives per room (the controller counts them; undo never gives one back).
const LIVES := 3
## Fragment shapes (art fragment_neon_01..10): the n-th fragment in reading order gets shape n % 10.
const FRAGMENT_SHAPES := 10

## Level characters (contract 7.5).
const CHAR_WALL := "#"
const CHAR_DIRT := "."
const CHAR_EMPTY := "-"
const CHAR_BOULDER := "O"
const CHAR_DIAMOND := "*"
const CHAR_SNAKE := "E"
const CHAR_ICE := "I"
const CHAR_BIG_DIAMOND := "D"
const CHAR_HERO := "P"
const CHAR_ROT_CW := "R"
const CHAR_ROT_CCW := "L"
const CHAR_EXIT := "X"
## Additions after contract 7.5 (announced to Developer B).
const CHAR_SECRET := "S"
const CHAR_CHEST_GOLD := "G"
const CHAR_CHEST_BLUE := "B"
## Room 1 guide additions (levels/tools/convert_guide_map.py writes them).
const CHAR_HIDDEN_CHEST := "H"   # gold chest drawn as a cracked wall until the friend snake reveals it
const CHAR_FRIEND := "F"         # trapped snake that becomes the friend
const CHAR_CRACK := "K"          # wall with a snake-sized crack
const CHAR_DOOR := "Q"           # stone door
## Message block (Terrain.MESSAGE): its text id and look come from the level JSON.
const CHAR_MESSAGE := "N"
const MESSAGE_STYLES: Array[String] = ["paper", "sign"]
## Room 2 guide additions (levels/tools/convert_room2_map.py writes them).
const CHAR_THIN_ICE := "T"
const CHAR_ESCAPE_ICE := "Z"
const CHAR_ICICLE := "V"
const CHAR_BAT := "A"
const CHAR_FROZEN := "U"
## Room 3 guide additions (levels/tools/convert_room3_map.py writes them).
const CHAR_CACTUS := "C"
const CHAR_SCORPION := "Y"
const CHAR_SUN_PLATE := "W"
const CHAR_SUN_DOOR := "M"
const VALID_CHARS := "#.-O*EIDPRLXSGBHFKQNTZVAUCYWM"
