extends State

@export var idle_time: float = 1.5

@onready var monster: Monster = owner as Monster

var idle_timer: float = 0.0

func enter(_previous_state_path: String, _data := {}) -> void:
	idle_timer = idle_time
	monster.stop_moving()

func physics_update(delta: float) -> void:
	idle_timer -= delta
	monster.apply_movement(delta)
	
	if idle_timer <= 0.0 and monster.is_navigation_ready():
		finished.emit("Wander", {})
	
	if monster.is_player_in_view():
		finished.emit("Stalk", {})
		monster.apply_movement(delta)
		return
