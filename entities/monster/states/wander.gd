extends State

@onready var monster: Monster = owner as Monster

func enter(_previous_state_path: String, _data := {}) -> void:
	var destination := monster.get_random_destination()
	monster.travel_to_position(destination)

func physics_update(delta: float) -> void:
	if monster.is_player_in_view():
		finished.emit("Stalk", {})
		monster.apply_movement(delta)
		return
	
	if monster.is_navigation_finished():
		finished.emit("Idle", {})
	else:
		monster.follow_path(delta)
	monster.apply_movement(delta)

func exit() -> void:
	monster.stop_moving()
