extends CanvasLayer

@onready var debug_label: Label = $DebugLabel

var debug_visible: bool = false

func _ready() -> void:
	debug_label.hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_F3:
				debug_visible = not debug_visible
				debug_label.visible = debug_visible

func _process(_delta: float) -> void:
	if not debug_visible:
		return

	var player := get_tree().current_scene.get_node("Player") as CharacterBody3D
	var monster := get_tree().current_scene.get_node("Monster") as Monster

	var lines: Array[String] = []

	lines.append("FPS: %d" % Engine.get_frames_per_second())
	lines.append("")

	if is_instance_valid(player):
		lines.append("Player XYZ: " + format_vector(player.global_position))
		lines.append("Player Speed: %.2f m/s" % player.get_real_velocity().length())
		lines.append("")

	if is_instance_valid(monster):
		lines.append("Monster XYZ: " + format_vector(monster.global_position))

		if is_instance_valid(monster.state_machine.state):
			lines.append("Monster State: " + str(monster.state_machine.state.name))

		if is_instance_valid(player):
			var distance := monster.global_position.distance_to(
				player.global_position
			)

			lines.append("Monster Distance: %.2f m" % distance)

	debug_label.text = "\n".join(lines)


func format_vector(vector: Vector3) -> String:
	return "%.2f, %.2f, %.2f" % [
		vector.x,
		vector.y,
		vector.z
	]
