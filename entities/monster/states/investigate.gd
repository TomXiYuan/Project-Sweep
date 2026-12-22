extends State

@onready var monster: Monster = owner as Monster

var investigation_position: Vector3

func enter(_previous_state_path: String, data := {}) -> void:
	investigation_position = data["position"]
	monster.travel_to_position(investigation_position)

func physics_update(delta: float) -> void:
	if monster.is_player_in_view():
		finished.emit("Stalk", {})
		monster.apply_movement(delta)
		return

	elif monster.is_navigation_finished():
		finished.emit("Search", {"position": investigation_position})
	else:
		monster.follow_path(delta)

	monster.apply_movement(delta)

func exit() -> void:
	monster.stop_moving()
