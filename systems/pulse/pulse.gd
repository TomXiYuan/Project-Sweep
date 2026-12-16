extends RefCounted
class_name Pulse

# Spatial properties
var origin: Vector3
var direction: Vector3 = Vector3.FORWARD
var up: Vector3 = Vector3.UP

# Angular properties
var horizontal_angle: float = 120.0
var vertical_angle: float = 90.0

# Pulse properties
var color: Color
var max_radius: float
var speed: float
var width: float
var edge_duration: float

# Runtime properties
var radius: float = 0.0
var age: float = 0.0

var lifespan: float:
	get:
		return max_radius / maxf(speed, 0.0001) + edge_duration

func _init(
	_origin: Vector3,
	_color: Color,
	_max_radius: float,
	_speed: float,
	_width: float,
	_edge_duration: float
) -> void:
	origin = _origin
	color = _color
	max_radius = _max_radius
	speed = _speed
	width = _width
	edge_duration = _edge_duration

func update(delta: float) -> void:
	age += delta
	radius = age * speed

func is_finished() -> bool:
	return age >= lifespan
