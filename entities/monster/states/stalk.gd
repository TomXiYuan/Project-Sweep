extends State

@export var min_stalk_distance: float = 8.0
@export var max_stalk_distance: float = 16.0
@export var preferred_distance: float = 12.0
@export var distance_tolerance: float = 1.0

@export var repath_interval: float = 0.2
@export var candidate_count: int = 16
@export var max_path_length: float = 20.0
@export var lose_distance: float = 18.0

@export var check_heights: Array[float] = [0.2, 1.0, 1.8]
@export var origin_height: float = 1.0
@export var body_radius: float = 0.4
@export var escape_commit_time: float = 1.5

@onready var monster: Monster = owner as Monster

var repath_timer: float
var destination: Vector3
var has_destination: bool
var escape_timer: float
var last_known_position: Vector3

func enter(_previous_state_path: String, _data := {}) -> void:
	repath_timer = 0.0
	has_destination = false
	escape_timer = 0.0
	if is_instance_valid(monster.player):
		last_known_position = monster.player.global_position
	monster.stop_moving()

func physics_update(delta: float) -> void:
	if not is_instance_valid(monster.player):
		monster.stop_moving()
		monster.apply_movement(delta)
		return

	var player_position := monster.player.global_position

	if monster.is_player_in_view():
		last_known_position = player_position

	if monster.global_position.distance_to(player_position) > lose_distance:
		finished.emit("Search", {"position": last_known_position})
		return

	repath_timer -= delta
	escape_timer -= delta
	if repath_timer <= 0.0 and monster.is_navigation_ready():
		repath_timer = repath_interval
		update_destination(player_position)

	if has_destination and not monster.is_navigation_finished():
		monster.follow_path(delta)
	else:
		has_destination = false
		monster.stop_moving()
		face_position(player_position)

	monster.apply_movement(delta)

func exit() -> void:
	monster.stop_moving()

func face_position(target: Vector3) -> void:
	target.y = monster.global_position.y
	if monster.global_position.distance_squared_to(target) > 0.01:
		monster.look_at(target, Vector3.UP)

## Navmesh points are on the floor, so test our own position from there too.
func feet_position() -> Vector3:
	return monster.global_position - Vector3.UP * origin_height

func update_destination(player_position: Vector3) -> void:
	if is_good_position(feet_position(), player_position, distance_tolerance):
		has_destination = false
		return

	# Finish the escape instead of picking a new random one every repath.
	if has_destination and escape_timer > 0.0:
		return

	if has_destination and is_good_position(destination, player_position, distance_tolerance):
		return

	has_destination = select_destination(player_position)

func is_good_position(point: Vector3, player_position: Vector3, tolerance := 0.0) -> bool:
	var distance := point.distance_to(player_position)

	if distance < min_stalk_distance - tolerance:
		return false
	if distance > max_stalk_distance + tolerance:
		return false

	return is_hidden(point)

func is_hidden(point: Vector3) -> bool:
	var camera := monster.player.get_viewport().get_camera_3d()
	if camera == null:
		return false

	var side := camera.global_basis.x * body_radius

	for height in check_heights:
		var center := point + Vector3.UP * height
		for sample in [center, center - side, center + side]:
			if monster.is_position_exposed(sample):
				return false

	return true

func select_destination(player_position: Vector3) -> bool:
	var nav_map := monster.navigation_agent.get_navigation_map()
	var center := NavigationServer3D.map_get_closest_point(nav_map, player_position)

	var exposed := not is_hidden(feet_position())
	var current_distance := monster.global_position.distance_to(player_position)
	var closest_allowed := minf(min_stalk_distance, current_distance) - 0.5

	var best_score: float = -INF
	var best_point: Vector3
	var found_point := false
	var angle_offset := randf() * TAU

	for i in range(candidate_count):
		var angle := angle_offset + TAU * i / candidate_count
		var radius := randf_range(min_stalk_distance, max_stalk_distance)
		var candidate := NavigationServer3D.map_get_closest_point(
			nav_map,
			center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		)

		var good := is_good_position(candidate, player_position)
		if not good and not exposed:
			continue

		if exposed and monster.global_position.distance_to(candidate) < 2.0:
			continue

		var path := NavigationServer3D.map_get_path(
			nav_map,
			monster.global_position,
			candidate,
			true,
			monster.navigation_agent.navigation_layers
		)

		if path.is_empty() or path[-1].distance_to(candidate) > 0.15:
			continue

		var path_length := 0.0
		var too_close := false

		for j in range(1, path.size()):
			path_length += path[j - 1].distance_to(path[j])
			var nearest := Geometry3D.get_closest_point_to_segment(
				player_position, path[j - 1], path[j])
			if nearest.distance_to(player_position) < closest_allowed:
				too_close = true

		var risky := too_close or path_length > max_path_length
		if risky and not exposed:
			continue

		var candidate_distance := candidate.distance_to(player_position)
		var score := -path_length - absf(candidate_distance - preferred_distance) * 2.0

		if good:
			score += 2000.0
		elif is_hidden(candidate):
			score += 1000.0
		else:
			score = candidate_distance * 2.0 - path_length * 0.5

		if too_close:
			score -= 500.0

		if score > best_score:
			best_score = score
			best_point = candidate
			found_point = true

	if found_point:
		destination = best_point
		monster.travel_to_position(destination)
		escape_timer = escape_commit_time if exposed else 0.0

	return found_point
