extends Node

signal noise_emitted(position: Vector3, radius: float)

func emit_noise(position: Vector3, radius: float) -> void:
	noise_emitted.emit(position, radius)
