class_name Monster extends CharacterBody3D

@export var move_speed: float = 3.0

@export var vision_distance: float = 10.0
@export var field_of_view: float = 90.0
@export_flags_3d_physics var vision_mask: int = 1

@onready var player: CharacterBody3D = get_tree().current_scene.find_child("Player") as CharacterBody3D

@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var state_machine: StateMachine = $StateMachine

@export var step_distance: float = 0.8
@onready var footstep_audio: AudioStreamPlayer3D = $AudioStreamPlayer3D
var distance_since_step: float = 0.0

@export var fov_buffer: float = 0.15

func _ready() -> void:
	NoiseManager.noise_emitted.connect(_on_noise_emitted)
	
func _on_noise_emitted(noise_position: Vector3, radius: float) -> void:
	if state_machine.state.name == "Stalk":
		return
		
	var distance := global_position.distance_to(noise_position)
	
	if distance <= radius:
		investigate(noise_position)

func apply_movement(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
		
	update_footsteps(delta)
	move_and_slide()

func travel_to_position(target: Vector3) -> void:
	navigation_agent.target_position = target

func follow_path(delta: float) -> void:
	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - global_position
	direction.y = 0.0

	if direction.length_squared() > 0.0025:
		look_at(global_position + direction, Vector3.UP)

	var desired_velocity := direction.limit_length(move_speed * delta) / delta

	velocity.x = desired_velocity.x
	velocity.z = desired_velocity.z

func stop_moving() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func is_navigation_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(
		navigation_agent.get_navigation_map()) != 0

func is_navigation_finished() -> bool:
	return navigation_agent.is_navigation_finished()

func get_random_destination() -> Vector3:
	return NavigationServer3D.map_get_random_point(
		navigation_agent.get_navigation_map(),
		navigation_agent.navigation_layers,
		true)

func investigate(target_position: Vector3) -> void:
	if not is_navigation_ready():
		return
	state_machine.transition_to("Investigate", {"position": target_position})

func is_player_in_view() -> bool:
	var to_player := player.global_position - global_position

	if to_player.length() > vision_distance: return false

	var forward := -global_basis.z.normalized()
	var alignment := forward.dot(to_player.normalized())
	var threshold := cos(deg_to_rad(field_of_view * 0.5))

	if alignment < threshold: return false
	
	return has_line_of_sight(player.global_position)

func has_line_of_sight(target_position: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position,
		target_position,
		vision_mask,
		[get_rid()]
	)

	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.get("collider") == player

func is_position_exposed(world_point: Vector3) -> bool:
	if not is_instance_valid(player):
		return true

	var camera := player.get_viewport().get_camera_3d()

	if camera == null:
		return true

	# Ignore positions behind the camera.
	if camera.is_position_behind(world_point):
		return false

	# Project the world position onto the screen.
	var screen_point := camera.unproject_position(world_point)
	var viewport_rect := camera.get_viewport().get_visible_rect()

	# Expand the screen rectangle by the FOV buffer.
	var margin := viewport_rect.size * fov_buffer

	var expanded_rect := Rect2(
		viewport_rect.position - margin,
		viewport_rect.size + margin * 2.0
	)

	if not expanded_rect.has_point(screen_point):
		return false

	# Check whether a wall obstructs the position.
	var excluded: Array[RID] = [get_rid()]

	if player is CollisionObject3D:
		excluded.append(player.get_rid())

	var query := PhysicsRayQueryParameters3D.create(
		camera.global_position,
		world_point,
		vision_mask,
		excluded
	)

	var result := get_world_3d().direct_space_state.intersect_ray(query)

	return result.is_empty()

func update_footsteps(delta: float) -> void:
	var horizontal_velocity := get_real_velocity()
	horizontal_velocity.y = 0.0

	if not is_on_floor():
		return

	if horizontal_velocity.length() < 0.1:
		return

	distance_since_step += horizontal_velocity.length() * delta

	if distance_since_step >= step_distance:
		distance_since_step -= step_distance
		play_footstep()

func play_footstep() -> void:
	footstep_audio.pitch_scale = randf_range(0.9, 1.1)
	footstep_audio.play()
