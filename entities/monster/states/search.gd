extends State

@export_group("Search Settings")
@export var search_radius: float = 4.0
@export var search_duration: float = 15.0
@export var max_search_points: int = 4
@export var min_point_spacing: float = 1.0
@export var max_path_length: float = 12.0

@onready var monster: Monster = owner as Monster

var search_origin: Vector3
var search_timer: float
var search_points: Array[Vector3] = []


func enter(_previous_state_path: String, data := {}) -> void:
	search_origin = NavigationServer3D.map_get_closest_point(
		monster.navigation_agent.get_navigation_map(),
		data["position"]
	)

	print("searching for player")
	search_timer = search_duration
	search_points.clear()

	monster.stop_moving()

func physics_update(delta: float) -> void:
	search_timer -= delta

	if monster.is_player_in_view():
		finished.emit("Stalk", {})
		monster.apply_movement(delta)
		return

	elif search_timer <= 0.0:
		finished.emit("Idle", {})

	elif search_points.is_empty() or monster.is_navigation_finished():
		monster.stop_moving()

		if search_points.size() >= max_search_points:
			finished.emit("Idle", {})
		elif not select_destination():
			finished.emit("Idle", {})

	else:
		monster.follow_path(delta)

	monster.apply_movement(delta)

func select_destination() -> bool:
	var nav_map := monster.navigation_agent.get_navigation_map()

	for i in range(15):
		var angle := randf() * TAU
		var distance := sqrt(randf()) * search_radius

		var offset := Vector3(
			cos(angle) * distance,
			0.0,
			sin(angle) * distance
		)

		var candidate := search_origin + offset

		candidate = NavigationServer3D.map_get_closest_point(
			nav_map,
			candidate
		)

		if not is_valid_search_point(candidate):
			continue

		search_points.append(candidate)
		monster.travel_to_position(candidate)

		return true

	return false

func is_valid_search_point(candidate: Vector3) -> bool:
	if candidate.distance_to(search_origin) > search_radius:
		return false

	if candidate.distance_to(monster.global_position) < min_point_spacing:
		return false

	for point in search_points:
		if candidate.distance_to(point) < min_point_spacing:
			return false

	var path := NavigationServer3D.map_get_path(
		monster.navigation_agent.get_navigation_map(),
		monster.global_position,
		candidate,
		true,
		monster.navigation_agent.navigation_layers
	)

	if path.is_empty():
		return false

	if path[-1].distance_to(candidate) > 0.15:
		return false

	var path_length: float = 0.0

	for i in range(1, path.size()):
		path_length += path[i - 1].distance_to(path[i])

	return path_length <= max_path_length

func exit() -> void:
	monster.stop_moving()
