class_name SimTypes
extends RefCounted
## Shared enums and constants of the pure simulation (no nodes, no signals).

## Kinds of things in the level. WALL and DIRT live in the terrain layer, the rest are SimObjects.
## The numeric value is what EventBus.object_landed(cell, kind) carries.
enum Kind { EMPTY, WALL, DIRT, BOULDER, DIAMOND, SNAKE, ICE, BIG_DIAMOND }

## Floor markings under the object layer.
enum Floor { NONE, ROT_CW, ROT_CCW, EXIT }

## Static terrain layer (drawn with a TileMapLayer, cheap to copy for undo).
enum Terrain { NONE, WALL, DIRT }

const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)
const DIRS: Array[Vector2i] = [UP, DOWN, LEFT, RIGHT]

const THEMES: Array[String] = ["jungle", "ice", "memory"]
const DEFAULT_THEME := "jungle"

## Ticks the hero spends turning in place before it can walk (Plan A: 3).
const HERO_TURN_TICKS := 3

## Ticks an object wobbles before it rolls off a round object (Plan A: 3-4).
const ROLL_WOBBLE_TICKS := 4

## Direction a snake starts patrolling in (and after a chamber rotation).
const SNAKE_START_DIR := Vector2i(-1, 0)

## Side length of the ice block (always 2×2, contract 7.5).
const ICE_SIZE := 2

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
const VALID_CHARS := "#.-O*EIDPRLX"
