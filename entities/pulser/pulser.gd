extends Node3D

@export var pulse_color: Color = Color.WHITE
@export var max_radius: float = 8.0
@export var speed: float = 8.0
@export var width: float = 0.01
@export var edge_duration: float = 10.0

@export var pulse_noise: float = 15.0

@export_range(1.0, 360.0, 1.0) var horizontal_angle: float = 60.0
@export_range(1.0, 180.0, 1.0) var vertical_angle: float = 90.0

@onready var pulse_audio: AudioStreamPlayer = $AudioStreamPlayer

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			fire()

func fire() -> void:
	var pulse = Pulse.new()
	var parent_basis = get_parent_node_3d().global_transform.basis.orthonormalized()
	
	pulse.origin = global_position
	pulse.direction = -parent_basis.z
	pulse.up = parent_basis.y
	pulse.horizontal_angle = horizontal_angle
	pulse.vertical_angle = vertical_angle
	
	pulse.color = pulse_color
	pulse.max_radius = max_radius
	pulse.speed = speed
	pulse.width = width
	pulse.edge_duration = edge_duration

	PulseManager.fire_pulse(pulse)
	NoiseManager.emit_noise(pulse.origin, pulse_noise)
	
	pulse_audio.play()
