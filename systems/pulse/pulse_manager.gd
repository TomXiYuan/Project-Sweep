extends Node

const MAX_PULSES := 64
const DATA_ROWS := 5

var pulses: Array[Pulse] = []
var pulse_image: Image
var pulse_texture: ImageTexture


func _ready() -> void:
	pulse_image = Image.create(MAX_PULSES, DATA_ROWS, false, Image.FORMAT_RGBAF)
	pulse_image.fill(Color(0.0, 0.0, 0.0, 0.0))

	pulse_texture = ImageTexture.create_from_image(
		pulse_image
	)

	RenderingServer.global_shader_parameter_set("pulse_data",pulse_texture)
	RenderingServer.global_shader_parameter_set("pulse_count", 0)

func fire_pulse(pulse: Pulse) -> void:
	if pulses.size() >= MAX_PULSES:
		pulses.pop_front()

	pulses.append(pulse)

func _process(delta: float) -> void:
	if pulses.is_empty():
		return

	# Update pulses and remove expired ones.
	for i in range(pulses.size() - 1, -1, -1):
		pulses[i].update(delta)

		if pulses[i].is_finished():
			pulses.remove_at(i)

	# Write pulse data.
	for i in range(pulses.size()):
		var p: Pulse = pulses[i]

		# Row 0: Origin + radius
		pulse_image.set_pixel(i, 0, Color(
			p.origin.x,
			p.origin.y,
			p.origin.z,
			p.radius
		))

		# Row 1: Color + width
		pulse_image.set_pixel(i, 1, Color(
			p.color.r,
			p.color.g,
			p.color.b,
			p.width
		))

		# Row 2: Pulse properties
		pulse_image.set_pixel(i, 2, Color(
			p.max_radius,
			p.speed,
			p.edge_duration,
			p.age
		))

		# Row 3: Direction + horizontal angle
		pulse_image.set_pixel(i, 3, Color(
			p.direction.x,
			p.direction.y,
			p.direction.z,
			cos(deg_to_rad(clampf(p.horizontal_angle, 1.0, 360.0) * 0.5))
		))

		# Row 4: Up direction + vertical angle
		pulse_image.set_pixel(i, 4, Color(
			p.up.x,
			p.up.y,
			p.up.z,
			cos(deg_to_rad(clampf(p.vertical_angle, 1.0, 180.0) * 0.5))
		))

	pulse_texture.update(pulse_image)

	RenderingServer.global_shader_parameter_set(
		"pulse_count",
		pulses.size()
	)
