extends Node
## Global signals (contract 7.2). Adding a signal is OK if announced; changing or removing is not.
## Vector2i cells are CURRENT grid coordinates (they change after a rotation).

# ---- Emitted by A (core) ----
signal room_loaded(room_id: String)
signal hero_moved(from_cell: Vector2i, to_cell: Vector2i)
signal hero_turned(dir: Vector2i)
signal dirt_cut(cell: Vector2i)
signal object_landed(cell: Vector2i, kind: int)          # kind = Sim kind (BOULDER, DIAMOND)
signal boulder_pushed(from_cell: Vector2i, to_cell: Vector2i)
signal diamond_collected(cell: Vector2i, collected: int, total: int)
signal exit_opened(cell: Vector2i)
signal rotation_warning(cell: Vector2i, clockwise: bool) # 0.5 s glow starts
signal rotation_started(clockwise: bool)
signal rotation_finished(clockwise: bool)                # data is already rotated
signal hero_died(cause: String)                          # "crushed" | "snake"
signal rewound(hero_cell: Vector2i)                      # after death; state restored
signal undo_performed(hero_cell: Vector2i)
signal room_restarted(hero_cell: Vector2i)
signal snake_killed(cell: Vector2i)
signal ice_broken(origin_cell: Vector2i)                 # top-left cell of the 2×2 ice block
signal message_nearby(msg_id: String)                    # hero is within 1 cell of a message
signal message_left(msg_id: String)
signal message_shown(msg_id: String)                     # bubble over a message wall (once per room)
signal final_diamond_touched()                           # room 3, big diamond
signal room_completed(room_id: String)                   # hero stepped onto the open exit

# ---- Emitted by B (meta) ----
signal skin_changed(skin_id: String)
signal purchase_state_changed(order_id: String, state: String)  # "waiting" | "paid" | "failed" | "cancelled"
signal game_paused(paused: bool)
