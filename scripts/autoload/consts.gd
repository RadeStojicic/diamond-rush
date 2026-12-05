extends Node
## Shared constants (contract 7.1). Do not change without agreement of both developers.

const N := 12                 # rotation chamber / legacy room size is N×N
const TILE := 48              # px
const TICK_HZ := 20           # simulation runs 20 times per second
const TICK := 1.0 / TICK_HZ
const STEP_TICKS := 4         # hero/boulder/diamond cross 1 cell in 4 ticks (200 ms)
const SNAKE_STEP_TICKS := 9
const PUSH_CHARGE_TICKS := 7  # push charge before the first push (~350 ms)
const HOLD_TICKS := 40        # hero holds a boulder overhead for 2 s, then gets crushed
const ROT_WARN_TIME := 0.5    # rotation-block glow before rotating (s)
const ROT_TIME := 0.35        # rotation animation duration (s)
const DEATH_FX_TIME := 1.2    # how long the sim waits after death so B can play the glitch
const DEATH_REWIND_MOVES := 3 # after death we rewind 3 moves
const ROOMS := ["room1", "room2", "room3"]
