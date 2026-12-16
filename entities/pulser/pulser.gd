extends Node3D

@onready var pulse_manager = get_node("/root/Main/PulseManager")

@export_group("Pulse Settings")
@export var pulse_color: Color = Color.WHITE
@export var max_radius: float = 10.0
@export var speed: float = 8.0
@export var width: float = 0.01
@export var edge_duration: float = 10.0

@export_group("Angular Settings")
@export_range(1.0, 360.0, 1.0)
var horizontal_angle: float = 60.0
@export_range(1.0, 180.0, 1.0)
var vertical_angle: float = 90.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			fire()

func fire() -> void:
	var pulse = Pulse.new(
		global_position,
		pulse_color,
		max_radius,
		speed,
		width,
		edge_duration
	)

	# Get the parent's orientation.
	var parent_basis = (
		get_parent_node_3d().global_transform.basis.orthonormalized()
	)

	# Set pulse orientation.
	pulse.direction = -parent_basis.z
	pulse.up = parent_basis.y

	# Set angular restrictions.
	pulse.horizontal_angle = horizontal_angle
	pulse.vertical_angle = vertical_angle

	pulse_manager.fire_pulse(pulse)
