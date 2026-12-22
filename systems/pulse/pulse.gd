extends RefCounted
class_name Pulse

var origin: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var up: Vector3 = Vector3.UP

var horizontal_angle: float = 120.0
var vertical_angle: float = 90.0

var color: Color
var max_radius: float
var speed: float
var width: float
var edge_duration: float

var radius: float = 0.0
var age: float = 0.0

var lifespan: float: 
	get: return max_radius / maxf(speed, 0.0001) + edge_duration

func update(delta: float) -> void:
	age += delta
	radius = age * speed

func is_finished() -> bool:
	return age >= lifespan
